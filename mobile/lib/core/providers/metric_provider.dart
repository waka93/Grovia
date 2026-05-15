import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/metric_config.dart';
import 'hub_provider.dart';

/// B13: Returns the list of MetricConfig for a given plant.
final plantMetricsProvider = FutureProvider.family<List<MetricConfig>, String>((ref, plantId) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getPlantMetrics(plantId);
});

/// Returns all metric configs from the hub (not plant-specific).
final allMetricsProvider = FutureProvider<List<MetricConfig>>((ref) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getMetrics();
});
