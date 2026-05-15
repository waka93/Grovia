import 'dart:async';
import 'dart:convert';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import '../models/sensor_reading.dart';

/// Subscribes to the hub's Mosquitto broker and exposes a stream of [SensorReading]s
/// and a stream of hub events.
///
/// B13: Subscribes to `grovia/nodes/+/metrics/+` (wildcard topic).
/// B4: Also subscribes to `grovia/hub/events/+` for tombstone events.
/// Exposes [readings] and [hubEvents] streams for use in Riverpod providers.
class MqttService {
  final String brokerHost;
  final int brokerPort;
  final String clientId;

  MqttService({required this.brokerHost, required this.brokerPort, required this.clientId});

  // Nullable so disconnect() is safe when called before connect() assigns _client.
  MqttServerClient? _client;
  final StreamController<SensorReading> _readingsController =
      StreamController<SensorReading>.broadcast();

  /// B4: Stream of hub-level events (e.g. plant_removed, metric_removed).
  final StreamController<Map<String, dynamic>> _hubEventsController =
      StreamController<Map<String, dynamic>>.broadcast();

  bool _disconnected = false;

  /// Stream of live sensor readings arriving via MQTT.
  Stream<SensorReading> get readings => _readingsController.stream;

  /// B4: Stream of hub events arriving on grovia/hub/events/+ topics.
  Stream<Map<String, dynamic>> get hubEvents => _hubEventsController.stream;

  Future<void> connect() async {
    final c = MqttServerClient.withPort(brokerHost, clientId, brokerPort);
    _client = c;
    c.logging(on: false);
    c.keepAlivePeriod = 30;
    c.autoReconnect = true;
    c.onDisconnected = _onDisconnected;

    // ADR-010: cleanStart=false (default) so broker queues tombstone events
    // published while offline and delivers them on reconnect.
    final connMessage = MqttConnectMessage()
        .withClientIdentifier(clientId);
    connMessage.variableHeader!.connectFlags.cleanStart = false;
    c.connectionMessage = connMessage;

    try {
      await c.connect();
    } catch (e) {
      c.disconnect();
      return;
    }

    if (c.connectionStatus!.state == MqttConnectionState.connected) {
      c.subscribe('grovia/nodes/+/metrics/+', MqttQos.atLeastOnce);
      // B4: subscribe to hub tombstone events
      c.subscribe('grovia/hub/events/+', MqttQos.atLeastOnce);
      c.updates?.listen(_onMessage);
    }
  }

  void _onMessage(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final msg in messages) {
      final recMessage = msg.payload as MqttPublishMessage;
      final topic = msg.topic;
      final payload = MqttPublishPayload.bytesToStringAsString(recMessage.payload.message);

      // B4: detect hub event messages and route to hubEvents stream
      if (topic.startsWith('grovia/hub/events/')) {
        try {
          final data = json.decode(payload) as Map<String, dynamic>;
          // Embed the event type from the topic (last segment)
          final parts = topic.split('/');
          data['event_type'] = parts.isNotEmpty ? parts.last : 'unknown';
          _hubEventsController.sink.add(data);
        } catch (_) {
          // Silently discard malformed hub event messages
        }
        continue;
      }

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
    if (_disconnected) return;
    _disconnected = true;
    _client?.autoReconnect = false;
    _client?.disconnect();
    _readingsController.close();
    _hubEventsController.close();
  }
}
