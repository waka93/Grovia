import 'package:mobile/core/models/metric_config.dart';
import 'package:mobile/core/models/plant.dart';
import 'package:mobile/core/services/hub_api_client.dart';

import 'fake_plant_data.dart';

/// A fake [HubApiClient] that records mutation calls for widget tests.
/// Subclasses the concrete class and overrides only the methods needed by tests.
class FakeHubApiClient extends HubApiClient {
  // Recorded mutation calls
  String? pairedNodeId;
  String? pairedPlantId;
  String? deletedMetricId;
  String? createdMetricLabel;
  bool createPlantCalled = false;
  Map<String, dynamic>? lastCreatedPlantBody;

  FakeHubApiClient() : super(baseUrl: 'http://fake-host');

  @override
  Future<Plant> createPlant(Map<String, dynamic> body) async {
    createPlantCalled = true;
    lastCreatedPlantBody = body;
    return fakePlant(id: 'new-plant-id');
  }

  @override
  Future<void> pairNode(String nodeId, String plantId) async {
    pairedNodeId = nodeId;
    pairedPlantId = plantId;
  }

  @override
  Future<void> deleteMetric(String id) async {
    deletedMetricId = id;
  }

  @override
  Future<MetricConfig> createMetric(Map<String, dynamic> body) async {
    createdMetricLabel = body['label'] as String?;
    return MetricConfig(
      id: body['id'] as String,
      label: body['label'] as String,
      unit: body['unit'] as String,
      conditionCodes: const {},
      sensorType: body['sensor_type'] as String,
    );
  }
}
