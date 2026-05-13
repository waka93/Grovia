import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/suggestion.dart';
import 'hub_provider.dart';
import 'metric_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';

/// B2: Returns suggestions for a given plant from the hub, including current
/// readings and thresholds so the hub can evaluate conditions server-side.
///
/// Watches [plantReadingsProvider] to reuse the shared MQTT+REST stream rather
/// than making a redundant HTTP call; watches [plantMetricsProvider] to get
/// units for the threshold map.
final suggestionProvider = FutureProvider.family<List<Suggestion>, String>((ref, plantId) async {
  final client = await ref.watch(hubApiClientProvider.future);

  // B2: fetch the plant to get its thresholds
  final plant = await ref.watch(singlePlantProvider(plantId).future);

  // Reuse the live readings stream (avoids a redundant getPlantReadings call)
  final readingsSnapshot = await ref.watch(plantReadingsProvider(plantId).future);

  // Fetch metrics to get unit strings for each threshold
  final metrics = await ref.watch(plantMetricsProvider(plantId).future);
  final metricUnitMap = {for (final m in metrics) m.id: m.unit};

  // Convert readings to the format expected by the hub API
  final readingsMap = <String, dynamic>{};
  for (final entry in readingsSnapshot.entries) {
    readingsMap[entry.key] = {
      'value': entry.value.value,
      'timestamp': entry.value.timestamp.toIso8601String(),
    };
  }

  // Convert thresholds to the format expected by the hub API
  final thresholdsMap = <String, dynamic>{};
  for (final entry in plant.thresholds.entries) {
    thresholdsMap[entry.key] = {
      'min': entry.value.desiredMin,
      'max': entry.value.desiredMax,
      'unit': metricUnitMap[entry.key] ?? '',
    };
  }

  return client.getSuggestions(plantId, readingsMap, thresholdsMap);
});
