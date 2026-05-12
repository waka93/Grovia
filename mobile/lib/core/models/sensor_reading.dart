class SensorReading {
  final String nodeId;
  final String metricId;
  final double value;
  final DateTime timestamp;

  const SensorReading({
    required this.nodeId,
    required this.metricId,
    required this.value,
    required this.timestamp,
  });

  factory SensorReading.fromJson(Map<String, dynamic> json) => SensorReading(
        nodeId: json['node_id'] as String,
        metricId: json['metric_id'] as String,
        value: (json['value'] as num).toDouble(),
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}
