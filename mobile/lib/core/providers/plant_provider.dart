import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/plant.dart';
import 'hub_provider.dart';

/// B13: Returns all plants from the hub.
final plantListProvider = FutureProvider<List<Plant>>((ref) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getPlants();
});

/// B13: Returns a single plant by ID.
final singlePlantProvider = FutureProvider.family<Plant, String>((ref, id) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getPlant(id);
});
