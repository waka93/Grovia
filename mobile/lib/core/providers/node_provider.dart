import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/sensor_node.dart';
import 'hub_provider.dart';

final nodeListProvider = FutureProvider<List<SensorNode>>((ref) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getNodes();
});
