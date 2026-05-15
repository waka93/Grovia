class SensorNode {
  final String id;
  final String name;
  final List<String> metrics;
  final List<String> actuators;

  const SensorNode({
    required this.id,
    required this.name,
    required this.metrics,
    required this.actuators,
  });

  factory SensorNode.fromJson(Map<String, dynamic> json) => SensorNode(
        id: json['id'] as String,
        name: json['name'] as String,
        metrics: List<String>.from(json['metrics'] as List),
        actuators: List<String>.from(json['actuators'] as List),
      );
}
