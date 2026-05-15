import '../../models/metric_config.dart';
import '../../models/plant.dart';
import '../../models/sensor_reading.dart';
import '../../models/suggestion.dart';
import '../../suggestion_registry.dart';
import 'suggestion_engine.dart';

class StaticSuggestionEngine implements SuggestionEngine {
  final ConditionRegistry registry;

  const StaticSuggestionEngine({required this.registry});

  @override
  Future<List<Suggestion>> suggest({
    required Plant plant,
    required Map<String, SensorReading> readings,
    required Map<String, MetricConfig> metrics,
  }) async {
    final suggestions = <Suggestion>[];
    for (final entry in readings.entries) {
      final metricId = entry.key;
      final reading = entry.value;
      final threshold = plant.thresholds[metricId];
      final metric = metrics[metricId];
      if (threshold == null || metric == null) continue;

      String? stateKey;
      MetricStatus severity;
      if (reading.value < threshold.desiredMin) {
        stateKey = 'LOW';
        severity = MetricStatus.low;
      } else if (reading.value > threshold.desiredMax) {
        stateKey = 'HIGH';
        severity = MetricStatus.high;
      } else {
        continue;
      }

      final conditionCode = metric.conditionCodes[stateKey];
      if (conditionCode == null) continue;
      final text = registry.resolve(conditionCode) ?? conditionCode;
      suggestions.add(Suggestion(conditionCode: conditionCode, text: text, severity: severity));
    }
    return suggestions;
  }
}
