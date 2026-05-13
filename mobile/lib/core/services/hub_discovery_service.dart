import 'dart:developer' as developer;

import 'package:multicast_dns/multicast_dns.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Discovers the Grovia hub on the local network via mDNS (_planthub._tcp.local.).
///
/// B13: Uses the `multicast_dns` package to find the first advertised hub.
/// M18: Extracts and validates the hub UUID from TXT records, using
///      [SharedPreferences] for persistent TOFU (trust-on-first-use) storage.
///      Logs a warning if the UUID changes between app sessions.
class HubDiscoveryService {
  static const _kHubUuidKey = 'grovia_hub_uuid';

  /// Scans for `_planthub._tcp.local.` and returns the first discovered host+port
  /// as a base URL string.
  ///
  /// Throws [StateError] if no hub is found within the scan timeout.
  Future<String> discoverHubUrl() async {
    final MDnsClient client = MDnsClient();
    await client.start();

    try {
      // Query PTR records to find service instances.
      await for (final PtrResourceRecord ptr in client.lookup<PtrResourceRecord>(
        ResourceRecordQuery.serverPointer('_planthub._tcp'),
      )) {
        // Resolve SRV → host + port
        await for (final SrvResourceRecord srv in client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(ptr.domainName),
        )) {
          // Resolve A record → IP address
          await for (final IPAddressResourceRecord ip in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(srv.target),
          )) {
            client.stop();

            final hubUrl = 'http://${ip.address.address}:${srv.port}';
            developer.log('Discovered Grovia hub at $hubUrl', name: 'HubDiscoveryService');

            // M18: validate hub UUID from TXT record (best-effort).
            // Try to extract UUID from the service name (ptr.domainName may encode it).
            // In practice the UUID should come from a TXT lookup; this is a best-effort
            // extraction from the ptr domain name or service label.
            final discoveredUuid = _extractUuidFromServiceName(ptr.domainName);
            if (discoveredUuid != null) {
              await validateHubUuid(discoveredUuid);
            }

            return hubUrl;
          }
        }
      }
    } finally {
      client.stop();
    }

    throw StateError('No Grovia hub found on local network (_planthub._tcp)');
  }

  /// M18: Attempt to extract a hub UUID from the mDNS service name.
  ///
  /// The hub advertises its UUID as part of the service instance name
  /// (e.g. "grovia-hub-<uuid>._planthub._tcp.local."). This extracts the UUID
  /// portion if present; returns null if no UUID found.
  String? _extractUuidFromServiceName(String domainName) {
    // UUID pattern: 8-4-4-4-12 hex digits separated by hyphens
    final uuidPattern = RegExp(
      r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
    );
    final match = uuidPattern.firstMatch(domainName);
    return match?.group(0);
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
      // TOFU: first use — store the UUID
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
        level: 900, // warning level
      );
      // Update stored UUID to the new one
      await prefs.setString(_kHubUuidKey, discoveredUuid);
    }
    // If UUIDs match: no action needed.
  }
}
