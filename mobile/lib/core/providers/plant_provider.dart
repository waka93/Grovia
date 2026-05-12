import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/plant.dart';

final plantListProvider = FutureProvider<List<Plant>>((ref) async {
  throw UnimplementedError('HubApiClient not wired in this provider stub');
});

final singlePlantProvider = FutureProvider.family<Plant, String>((ref, id) async {
  throw UnimplementedError('HubApiClient not wired in this provider stub');
});
