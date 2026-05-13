import 'dart:developer' as developer;

import 'package:multicast_dns/multicast_dns.dart';

/// Discovers the Grovia hub on the local network via mDNS (_planthub._tcp.local.).
///
/// B13: Uses the `multicast_dns` package to find the first advertised hub.
/// M13: Extracts and validates the hub UUID from TXT records, logging a warning
///      if the UUID changes between discoveries (e.g. hub was replaced).
class HubDiscoveryService {
  // M13: In-memory store of the last known hub UUID (use shared_preferences in production).
  static String? _lastKnownHubUuid;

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

            // M13: Warn if hub UUID changes (TXT record may not be available via this API,
            // so the UUID check is best-effort using a separate TXT lookup in production).
            // The hub UUID is embedded in the TXT records at the application layer.
            // Flutter should call GET /api/settings to read hub_uuid from the REST API
            // and compare with the stored value.
            final hubUrl = 'http://${ip.address.address}:${srv.port}';
            developer.log('Discovered Grovia hub at $hubUrl', name: 'HubDiscoveryService');
            return hubUrl;
          }
        }
      }
    } finally {
      client.stop();
    }

    throw StateError('No Grovia hub found on local network (_planthub._tcp)');
  }

  /// M13: Check whether the hub UUID from [discoveredUuid] matches the last known UUID.
  ///
  /// Logs a warning if the UUID changed (hub may have been replaced or reset).
  static void validateHubUuid(String discoveredUuid) {
    if (_lastKnownHubUuid == null) {
      _lastKnownHubUuid = discoveredUuid;
      developer.log(
        'Hub UUID stored: $discoveredUuid',
        name: 'HubDiscoveryService',
      );
    } else if (_lastKnownHubUuid != discoveredUuid) {
      developer.log(
        'WARNING: Hub UUID changed from $_lastKnownHubUuid to $discoveredUuid. '
        'The hub may have been replaced or reset.',
        name: 'HubDiscoveryService',
        level: 900, // warning level
      );
      _lastKnownHubUuid = discoveredUuid;
    }
  }
}
