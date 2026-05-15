class SensorNode {
  final String id;
  final String name;
  final List<String> metrics;
  final List<String> actuators;
  final DateTime? lastSeen;
  final int pollingIntervalSeconds;

  const SensorNode({
    required this.id,
    required this.name,
    required this.metrics,
    required this.actuators,
    this.lastSeen,
    this.pollingIntervalSeconds = 60,
  });

  factory SensorNode.fromJson(Map<String, dynamic> json) => SensorNode(
        id: json['id'] as String,
        name: json['name'] as String,
        metrics: List<String>.from(json['metrics'] as List),
        actuators: List<String>.from(json['actuators'] as List),
        lastSeen: json['last_seen'] != null
            ? DateTime.parse(json['last_seen'] as String)
            : null,
        pollingIntervalSeconds:
            json['polling_interval_seconds'] as int? ?? 60,
      );
}
