import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/hub_api_client.dart';
import '../services/hub_discovery_service.dart';
import 'metric_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';

/// B13: FutureProvider that discovers the hub once per app session via mDNS.
final hubInfoProvider = FutureProvider<HubInfo>((ref) async {
  return HubDiscoveryService().discoverHub();
});

/// B13: Convenience provider for the REST base URL (derived from hubInfoProvider).
final hubBaseUrlProvider = FutureProvider<String>((ref) async {
  final info = await ref.watch(hubInfoProvider.future);
  return info.baseUrl;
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
///
/// Must be `ref.watch`-ed by at least one widget to activate (HomeScreen does this).
final hubEventListenerProvider = Provider<void>((ref) {
  StreamSubscription<Map<String, dynamic>>? subscription;
  ref.listen(mqttServiceProvider, (previous, next) {
    subscription?.cancel();
    subscription = null;
    next.whenData((mqttService) {
      subscription = mqttService.hubEvents.listen((event) {
        final eventType = event['event_type'] as String? ?? '';
        if (eventType == 'plant_removed') {
          ref.invalidate(plantListProvider);
        } else if (eventType == 'metric_removed') {
          ref.invalidate(plantMetricsProvider);
          ref.invalidate(allMetricsProvider);
        }
      });
    });
  });
  ref.onDispose(() => subscription?.cancel());
});
