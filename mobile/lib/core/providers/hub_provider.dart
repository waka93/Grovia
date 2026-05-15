import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/hub_api_client.dart';
import '../services/hub_discovery_service.dart';
import 'metric_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';

const kManualHubUrlKey = 'grovia_manual_hub_url';
const kMqttClientIdKey = 'grovia_mqtt_client_id';

/// B13: FutureProvider that discovers the hub once per app session.
///
/// ADR-008: checks for a manually configured hub URL first (stored in
/// SharedPreferences). Falls back to mDNS discovery with a 10-second timeout.
final hubInfoProvider = FutureProvider<HubInfo>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  final manualUrl = prefs.getString(kManualHubUrlKey);
  if (manualUrl != null && manualUrl.isNotEmpty) {
    return HubInfo(baseUrl: manualUrl, mqttPort: 1883);
  }
  return HubDiscoveryService()
      .discoverHub()
      .timeout(const Duration(seconds: 10));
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
