import 'package:dio/dio.dart';
import '../models/app_settings.dart';
import '../models/metric_config.dart';
import '../models/plant.dart';
import '../models/sensor_reading.dart';
import '../models/suggestion.dart';

/// REST client for all Grovia hub endpoints.
///
/// B13: All network calls use Dio. The hub base URL comes from [HubDiscoveryService].
class HubApiClient {
  final Dio _dio;

  HubApiClient({required String baseUrl})
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        ));

  /// GET /api/plants
  Future<List<Plant>> getPlants() async {
    final response = await _dio.get<List<dynamic>>('/api/plants');
    return (response.data ?? [])
        .map((json) => Plant.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/plants/{id}
  Future<Plant> getPlant(String id) async {
    final response = await _dio.get<Map<String, dynamic>>('/api/plants/$id');
    return Plant.fromJson(response.data!);
  }

  /// GET /api/plants/{plantId}/metrics
  Future<List<MetricConfig>> getPlantMetrics(String plantId) async {
    final response =
        await _dio.get<List<dynamic>>('/api/plants/$plantId/metrics');
    return (response.data ?? [])
        .map((json) => MetricConfig.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/plants/{plantId}/readings
  Future<Map<String, SensorReading>> getPlantReadings(String plantId) async {
    final response =
        await _dio.get<Map<String, dynamic>>('/api/plants/$plantId/readings');
    final data = response.data ?? {};
    return data.map(
      (metricId, json) => MapEntry(
        metricId,
        SensorReading.fromJson(json as Map<String, dynamic>),
      ),
    );
  }

  /// POST /api/suggestions
  ///
  /// B2: includes readings and thresholds in the request body so the hub can
  /// evaluate conditions without an additional DB round-trip.
  Future<List<Suggestion>> getSuggestions(
    String plantId,
    Map<String, dynamic> readings,
    Map<String, dynamic> thresholds,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/suggestions',
      data: {
        'plant_id': plantId,
        'readings': readings,
        'thresholds': thresholds,
      },
    );
    final items = (response.data?['suggestions'] as List<dynamic>? ?? []);
    return items
        .map((json) => Suggestion.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/settings
  Future<AppSettings> getSettings() async {
    final response =
        await _dio.get<Map<String, dynamic>>('/api/settings');
    return AppSettings.fromJson(response.data!);
  }

  /// PUT /api/settings
  Future<void> updateSettings(Map<String, dynamic> patch) async {
    await _dio.put<void>('/api/settings', data: patch);
  }

  /// POST /api/irrigation/{nodeId}/trigger
  Future<void> triggerIrrigation(String nodeId, {String actuatorId = 'relay_1'}) async {
    await _dio.post<void>(
      '/api/irrigation/$nodeId/trigger',
      data: {'actuator_id': actuatorId},
    );
  }

  /// POST /api/irrigation/{nodeId}/stop
  ///
  /// m7: Stop active irrigation for the given node and actuator.
  Future<void> stopIrrigation(String nodeId, {String actuatorId = 'relay_1'}) async {
    await _dio.post<void>(
      '/api/irrigation/$nodeId/stop',
      data: {'actuator_id': actuatorId},
    );
  }
}
