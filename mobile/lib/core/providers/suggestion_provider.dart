import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/suggestion.dart';
import 'hub_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';

/// B2: Returns suggestions for a given plant from the hub, including current
/// readings and thresholds so the hub can evaluate conditions server-side.
final suggestionProvider = FutureProvider.family<List<Suggestion>, String>((ref, plantId) async {
  final client = await ref.watch(hubApiClientProvider.future);

  // B2: fetch the plant to get its thresholds
  final plant = await ref.watch(singlePlantProvider(plantId).future);

  // B2: fetch the latest readings for this plant
  final readingsSnapshot = await client.getPlantReadings(plantId);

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
      'unit': '',  // unit is on the MetricConfig, not the threshold
    };
  }

  return client.getSuggestions(plantId, readingsMap, thresholdsMap);
});
