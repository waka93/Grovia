import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/sensor_reading.dart';
import '../services/mqtt_service.dart';
import 'hub_provider.dart';
import 'plant_provider.dart';

/// B13: MqttService singleton provider — one shared MQTT connection per app session.
final mqttServiceProvider = FutureProvider<MqttService>((ref) async {
  final baseUrl = await ref.watch(hubBaseUrlProvider.future);
  // Extract host from the base URL (strip http:// and port)
  final uri = Uri.parse(baseUrl);
  final service = MqttService(brokerHost: uri.host, brokerPort: 1883);
  await service.connect();
  ref.onDispose(service.disconnect);
  return service;
});

/// B13: Plant readings provider that merges the REST snapshot with live MQTT updates.
///
/// Starts with the REST snapshot from GET /api/plants/{plantId}/readings, then
/// overlays any newer readings arriving on the MQTT stream.
final plantReadingsProvider =
    StreamProvider.family<Map<String, SensorReading>, String>((ref, plantId) async* {
  // Get the plant to know its nodeId
  final plant = await ref.watch(singlePlantProvider(plantId).future);
  final nodeId = plant.nodeId;

  // Fetch the REST snapshot
  final client = await ref.watch(hubApiClientProvider.future);
  final snapshot = await client.getPlantReadings(plantId);
  final current = Map<String, SensorReading>.from(snapshot);
  yield current;

  // Overlay MQTT live updates for this plant's node
  final mqttService = await ref.watch(mqttServiceProvider.future);
  await for (final reading in mqttService.readings) {
    if (reading.nodeId == nodeId) {
      current[reading.metricId] = reading;
      yield Map<String, SensorReading>.from(current);
    }
  }
});
