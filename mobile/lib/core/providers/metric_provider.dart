import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/metric_config.dart';

final plantMetricsProvider = FutureProvider.family<List<MetricConfig>, String>((ref, plantId) async {
  throw UnimplementedError('HubApiClient not wired in this provider stub');
});
