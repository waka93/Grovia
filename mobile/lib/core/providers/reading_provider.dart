import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/sensor_reading.dart';
import '../services/mqtt_service.dart';
import 'hub_provider.dart';
import 'plant_provider.dart';

/// B13: MqttService singleton provider — one shared MQTT connection per app session.
/// Uses the MQTT port from hub discovery (TXT record, default 1883).
/// ADR-010: client ID is generated once and persisted so cleanStart=false delivers
/// queued tombstone events on reconnect with the same session.
final mqttServiceProvider = FutureProvider<MqttService>((ref) async {
  final info = await ref.watch(hubInfoProvider.future);
  final prefs = await SharedPreferences.getInstance();
  var clientId = prefs.getString(kMqttClientIdKey);
  if (clientId == null) {
    clientId = 'grovia-flutter-${DateTime.now().millisecondsSinceEpoch}';
    await prefs.setString(kMqttClientIdKey, clientId);
  }
  final uri = Uri.parse(info.baseUrl);
  final service = MqttService(brokerHost: uri.host, brokerPort: info.mqttPort, clientId: clientId);
  // Register dispose before connect() so a mid-flight invalidation still cleans up.
  ref.onDispose(service.disconnect);
  await service.connect();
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

  if (nodeId == null) return;

  // Overlay MQTT live updates for this plant's node
  final mqttService = await ref.watch(mqttServiceProvider.future);
  await for (final reading in mqttService.readings) {
    if (reading.nodeId == nodeId) {
      current[reading.metricId] = reading;
      yield Map<String, SensorReading>.from(current);
    }
  }
});
