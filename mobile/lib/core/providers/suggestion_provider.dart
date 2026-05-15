import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_settings.dart';
import '../models/suggestion.dart';
import '../services/suggestion/gpt_suggestion_engine.dart';
import '../services/suggestion/static_suggestion_engine.dart';
import '../suggestion_registry.dart';
import 'hub_provider.dart';
import 'metric_provider.dart';
import 'plant_provider.dart';
import 'reading_provider.dart';
import 'settings_provider.dart';

final suggestionProvider = FutureProvider.family<List<Suggestion>, String>((ref, plantId) async {
  final settings = await ref.watch(settingsProvider.future);
  final plant = await ref.watch(singlePlantProvider(plantId).future);
  final readingsSnapshot = await ref.watch(plantReadingsProvider(plantId).future);
  final metricList = await ref.watch(plantMetricsProvider(plantId).future);
  final metricsMap = {for (final m in metricList) m.id: m};

  if (settings.suggestionMode == SuggestionMode.gpt) {
    final client = await ref.watch(hubApiClientProvider.future);
    return GptSuggestionEngine(client: client)
        .suggest(plant: plant, readings: readingsSnapshot, metrics: metricsMap);
  }
  return StaticSuggestionEngine(registry: ConditionRegistry.instance)
      .suggest(plant: plant, readings: readingsSnapshot, metrics: metricsMap);
});
