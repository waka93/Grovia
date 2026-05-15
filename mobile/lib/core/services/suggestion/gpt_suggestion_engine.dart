import '../../models/metric_config.dart';
import '../../models/plant.dart';
import '../../models/sensor_reading.dart';
import '../../models/suggestion.dart';
import '../hub_api_client.dart';
import 'suggestion_engine.dart';

class GptSuggestionEngine implements SuggestionEngine {
  final HubApiClient client;

  const GptSuggestionEngine({required this.client});

  @override
  Future<List<Suggestion>> suggest({
    required Plant plant,
    required Map<String, SensorReading> readings,
    required Map<String, MetricConfig> metrics,
  }) async {
    final readingsMap = <String, dynamic>{};
    for (final entry in readings.entries) {
      readingsMap[entry.key] = {
        'value': entry.value.value,
        'timestamp': entry.value.timestamp.toIso8601String(),
      };
    }

    final thresholdsMap = <String, dynamic>{};
    for (final entry in plant.thresholds.entries) {
      thresholdsMap[entry.key] = {
        'min': entry.value.desiredMin,
        'max': entry.value.desiredMax,
        'unit': metrics[entry.key]?.unit ?? '',
      };
    }

    return client.getSuggestions(plant.id, readingsMap, thresholdsMap);
  }
}
