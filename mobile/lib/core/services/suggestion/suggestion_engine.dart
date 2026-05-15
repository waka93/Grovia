import '../../models/metric_config.dart';
import '../../models/plant.dart';
import '../../models/sensor_reading.dart';
import '../../models/suggestion.dart';

abstract class SuggestionEngine {
  Future<List<Suggestion>> suggest({
    required Plant plant,
    required Map<String, SensorReading> readings,
    required Map<String, MetricConfig> metrics,
  });
}
