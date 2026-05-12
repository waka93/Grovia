class MetricConfig {
  final String id;
  final String label;
  final String unit;
  final Map<String, String> conditionCodes;
  final String sensorType;

  const MetricConfig({
    required this.id,
    required this.label,
    required this.unit,
    required this.conditionCodes,
    required this.sensorType,
  });

  factory MetricConfig.fromJson(Map<String, dynamic> json) => MetricConfig(
        id: json['id'] as String,
        label: json['label'] as String,
        unit: json['unit'] as String,
        conditionCodes: Map<String, String>.from(json['condition_codes'] as Map),
        sensorType: json['sensor_type'] as String,
      );
}
