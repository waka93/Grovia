import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/hub_api_client.dart';
import '../services/hub_discovery_service.dart';
import 'metric_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';

/// B13: FutureProvider that discovers the hub URL via mDNS once per app session.
final hubBaseUrlProvider = FutureProvider<String>((ref) async {
  return HubDiscoveryService().discoverHubUrl();
});

/// B13: Derives a [HubApiClient] from the discovered base URL.
final hubApiClientProvider = FutureProvider<HubApiClient>((ref) async {
  final baseUrl = await ref.watch(hubBaseUrlProvider.future);
  return HubApiClient(baseUrl: baseUrl);
});

/// B4: Provider that listens for hub tombstone events from the MQTT service
/// and invalidates the relevant providers when events arrive.
///
/// Watches `grovia/hub/events/+` and:
/// - `plant_removed` → invalidate [plantListProvider]
/// - `metric_removed` → invalidate [plantMetricsProvider] (all family entries)
final hubEventListenerProvider = Provider<void>((ref) {
  ref.listen(mqttServiceProvider, (previous, next) {
    next.whenData((mqttService) {
      mqttService.hubEvents.listen((event) {
        final eventType = event['event_type'] as String? ?? '';
        if (eventType == 'plant_removed') {
          ref.invalidate(plantListProvider);
        } else if (eventType == 'metric_removed') {
          // plantMetricsProvider is a family provider — invalidate all entries
          ref.invalidate(plantMetricsProvider);
        }
      });
    });
  });
});
