export 'metric_threshold.dart';

import 'metric_threshold.dart';

class Plant {
  final String id;
  final String name;
  final String speciesId;
  final String speciesName;
  final String typeId;
  final String? nodeId;  // B8: optional — plant can exist without a paired sensor node
  final Map<String, MetricThreshold> thresholds;
  final String? photoUrl;
  final DateTime createdAt;

  const Plant({
    required this.id,
    required this.name,
    required this.speciesId,
    required this.speciesName,
    required this.typeId,
    this.nodeId,
    required this.thresholds,
    this.photoUrl,
    required this.createdAt,
  });

  factory Plant.fromJson(Map<String, dynamic> json) => Plant(
        id: json['id'] as String,
        name: json['name'] as String,
        speciesId: json['species_id'] as String,
        speciesName: json['species_name'] as String,
        typeId: json['type_id'] as String,
        nodeId: json['node_id'] as String?,  // B8: nullable
        thresholds: (json['thresholds'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, MetricThreshold.fromJson(v as Map<String, dynamic>)),
        ),
        photoUrl: json['photo_url'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}
