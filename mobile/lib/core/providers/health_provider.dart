import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/sensor_reading.dart';
import 'metric_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';

/// M6: Health status for a plant — determined by the worst metric status.
enum PlantHealthStatus { green, yellow, red, noData }

const _kBorderlineBandFraction = 0.10;

/// M6: Computes the worst-case health status for a plant by comparing each
/// metric reading against the plant's desired thresholds.
///
/// - green : all metrics within range
/// - yellow: one metric borderline (within 10% of either threshold boundary)
/// - red   : one or more metrics outside range
/// - noData: no readings available
final plantHealthProvider =
    FutureProvider.family<PlantHealthStatus, String>((ref, plantId) async {
  final plant = await ref.watch(singlePlantProvider(plantId).future);
  final metrics = await ref.watch(plantMetricsProvider(plantId).future);

  // Use the latest readings snapshot (first event from stream)
  final readingsAsync = ref.watch(plantReadingsProvider(plantId));
  final Map<String, SensorReading> readings =
      readingsAsync.valueOrNull ?? {};

  if (readings.isEmpty) return PlantHealthStatus.noData;

  PlantHealthStatus worst = PlantHealthStatus.green;

  for (final metric in metrics) {
    final reading = readings[metric.id];
    if (reading == null) continue;

    final threshold = plant.thresholds[metric.id];
    if (threshold == null) continue;

    final value = reading.value;
    final min = threshold.desiredMin;
    final max = threshold.desiredMax;
    final range = max - min;

    if (value < min || value > max) {
      // Out of range → red (worst possible)
      return PlantHealthStatus.red;
    }

    // Borderline: within _kBorderlineBandFraction of the range from either boundary
    final band = range * _kBorderlineBandFraction;
    if (value < (min + band) || value > (max - band)) {
      worst = PlantHealthStatus.yellow;
    }
  }

  return worst;
});
