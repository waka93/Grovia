import 'dart:async';
import 'dart:convert';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../models/sensor_reading.dart';

/// Subscribes to the hub's Mosquitto broker and exposes a stream of [SensorReading]s.
///
/// B13: Subscribes to `grovia/nodes/+/metrics/+` (wildcard topic).
/// Exposes [readings] stream for use in Riverpod providers.
class MqttService {
  final String brokerHost;
  final int brokerPort;

  MqttService({required this.brokerHost, required this.brokerPort});

  late final MqttServerClient _client;
  final StreamController<SensorReading> _readingsController =
      StreamController<SensorReading>.broadcast();

  /// Stream of live sensor readings arriving via MQTT.
  Stream<SensorReading> get readings => _readingsController.stream;

  Future<void> connect() async {
    _client = MqttServerClient.withPort(brokerHost, 'grovia-flutter-${DateTime.now().millisecondsSinceEpoch}', brokerPort);
    _client.logging(on: false);
    _client.keepAlivePeriod = 30;
    _client.autoReconnect = true;
    _client.onDisconnected = _onDisconnected;

    final connMessage = MqttConnectMessage()
        .withClientIdentifier('grovia-flutter-${DateTime.now().millisecondsSinceEpoch}')
        .startClean();
    _client.connectionMessage = connMessage;

    try {
      await _client.connect();
    } catch (e) {
      _client.disconnect();
      return;
    }

    if (_client.connectionStatus!.state == MqttConnectionState.connected) {
      _client.subscribe('grovia/nodes/+/metrics/+', MqttQos.atLeastOnce);
      _client.updates?.listen(_onMessage);
    }
  }

  void _onMessage(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final msg in messages) {
      final recMessage = msg.payload as MqttPublishMessage;
      final topic = msg.topic;
      final payload = MqttPublishPayload.bytesToStringAsString(recMessage.payload.message);

      try {
        final parts = topic.split('/');
        if (parts.length < 5) continue;
        final nodeId = parts[2];
        final metricId = parts[4];

        final data = json.decode(payload) as Map<String, dynamic>;
        final reading = SensorReading(
          nodeId: nodeId,
          metricId: metricId,
          value: (data['value'] as num).toDouble(),
          timestamp: DateTime.parse(data['timestamp'] as String),
        );
        _readingsController.add(reading);
      } catch (_) {
        // Silently discard malformed messages
      }
    }
  }

  void _onDisconnected() {
    // Auto-reconnect is enabled; nothing to do here.
  }

  void disconnect() {
    _client.disconnect();
    _readingsController.close();
  }
}
