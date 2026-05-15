import 'dart:developer' as developer;

import 'package:multicast_dns/multicast_dns.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the result of a successful hub discovery.
class HubInfo {
  final String baseUrl;
  final int mqttPort;

  const HubInfo({required this.baseUrl, required this.mqttPort});
}

/// Discovers the Grovia hub on the local network via mDNS (_planthub._tcp.local.).
///
/// B13: Uses the `multicast_dns` package to find the first advertised hub.
/// M18: Reads the hub UUID from TXT records for TOFU (trust-on-first-use)
///      validation, using [SharedPreferences] for persistent storage.
///      Logs a warning if the UUID changes between app sessions.
class HubDiscoveryService {
  static const _kHubUuidKey = 'grovia_hub_uuid';

  /// Scans for `_planthub._tcp.local.` and returns a [HubInfo] with the hub's
  /// REST base URL and MQTT port (from TXT record, defaulting to 1883).
  ///
  /// Throws [StateError] if no hub is found within the scan timeout.
  Future<HubInfo> discoverHub() async {
    final MDnsClient client = MDnsClient();
    await client.start();

    try {
      await for (final PtrResourceRecord ptr in client.lookup<PtrResourceRecord>(
        ResourceRecordQuery.serverPointer('_planthub._tcp'),
      )) {
        await for (final SrvResourceRecord srv in client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(ptr.domainName),
        )) {
          await for (final IPAddressResourceRecord ip in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(srv.target),
          )) {
            // M18: read hub UUID and mqtt_port from TXT record (best-effort)
            String? discoveredUuid;
            int mqttPort = 1883;
            await for (final TxtResourceRecord txt in client.lookup<TxtResourceRecord>(
              ResourceRecordQuery.text(ptr.domainName),
            )) {
              final txtValues = _parseTxt(txt.text);
              discoveredUuid = txtValues['hub_uuid'];
              final portStr = txtValues['mqtt_port'];
              if (portStr != null) {
                final parsed = int.tryParse(portStr);
                if (parsed != null && parsed >= 1 && parsed <= 65535) {
                  mqttPort = parsed;
                }
              }
              break;
            }

            client.stop();

            final baseUrl = 'http://${ip.address.address}:${srv.port}';
            developer.log('Discovered Grovia hub at $baseUrl (MQTT port: $mqttPort)', name: 'HubDiscoveryService');

            if (discoveredUuid != null) {
              await validateHubUuid(discoveredUuid);
            }

            return HubInfo(baseUrl: baseUrl, mqttPort: mqttPort);
          }
        }
      }
    } finally {
      client.stop();
    }

    throw StateError('No Grovia hub found on local network (_planthub._tcp)');
  }

  /// M18: Parse TXT record into key=value pairs.
  Map<String, String> _parseTxt(String txtText) {
    final result = <String, String>{};
    for (final pair in txtText.split('\n')) {
      final idx = pair.indexOf('=');
      if (idx > 0) {
        result[pair.substring(0, idx).trim()] = pair.substring(idx + 1).trim();
      }
    }
    return result;
  }

  /// M18: Validate discovered hub UUID using persistent SharedPreferences storage.
  ///
  /// TOFU (trust-on-first-use): if no UUID is stored, stores the new UUID.
  /// If stored UUID differs from [discoveredUuid], logs a warning (hub may have
  /// been replaced or reset) and updates the stored value.
  static Future<void> validateHubUuid(String discoveredUuid) async {
    final prefs = await SharedPreferences.getInstance();
    final storedUuid = prefs.getString(_kHubUuidKey);

    if (storedUuid == null) {
      await prefs.setString(_kHubUuidKey, discoveredUuid);
      developer.log(
        'Hub UUID stored (TOFU): $discoveredUuid',
        name: 'HubDiscoveryService',
      );
    } else if (storedUuid != discoveredUuid) {
      developer.log(
        'WARNING: Hub UUID changed from $storedUuid to $discoveredUuid. '
        'The hub may have been replaced or reset.',
        name: 'HubDiscoveryService',
        level: 900,
      );
      await prefs.setString(_kHubUuidKey, discoveredUuid);
    }
  }
}
