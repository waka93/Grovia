import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/metric_threshold.dart';
import '../models/species_result.dart';
import 'hub_provider.dart';

final speciesSearchProvider =
    FutureProvider.family<List<SpeciesResult>, String>((ref, query) async {
  if (query.isEmpty) return [];
  final client = await ref.watch(hubApiClientProvider.future);
  return client.searchSpecies(query);
});

final speciesConditionsProvider =
    FutureProvider.family<Map<String, MetricThreshold>, String>((ref, speciesId) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getSpeciesConditions(speciesId);
});
