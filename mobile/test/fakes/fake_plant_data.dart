import 'package:mobile/core/models/plant.dart';
import 'package:mobile/core/models/sensor_node.dart';

Plant fakePlant({
  String id = 'plant-id-1',
  String typeId = 'tomato',
  String typeName = 'Tomato',
  String nodeId = 'node-1',
  Map<String, MetricThreshold> thresholds = const {},
}) {
  return Plant(
    id: id,
    name: '$typeName #1',
    speciesId: 'sp-1',
    speciesName: 'Solanum lycopersicum',
    typeId: typeId,
    nodeId: nodeId,
    thresholds: thresholds,
    createdAt: DateTime(2026, 5, 12),
  );
}

SensorNode fakeSensorNode({
  String id = 'node-id-1',
  String name = 'Test Sensor',
  List<String> metrics = const ['soil_moisture'],
  List<String> actuators = const ['relay_1'],
}) {
  return SensorNode(
    id: id,
    name: name,
    metrics: metrics,
    actuators: actuators,
  );
}
