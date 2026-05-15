import 'package:mobile/core/models/plant.dart';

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
