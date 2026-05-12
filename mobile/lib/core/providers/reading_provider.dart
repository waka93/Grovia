import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/sensor_reading.dart';

final plantReadingsProvider = FutureProvider.family<Map<String, SensorReading>, String>((ref, plantId) async {
  throw UnimplementedError('HubApiClient not wired in this provider stub');
});
