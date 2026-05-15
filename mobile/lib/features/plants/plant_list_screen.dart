import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/plant.dart';
import '../../core/providers/health_provider.dart';
import '../../core/providers/plant_provider.dart';
import 'plant_detail_screen.dart';

/// Resolves both the filtered plant list and each plant's health status in a
/// single async step so the list screen only needs one pump to render colors.
final _plantListWithHealthProvider =
    FutureProvider.family<List<(Plant, PlantHealthStatus)>, String>(
        (ref, typeId) async {
  final plants = await ref.watch(plantListProvider.future);
  final filtered = plants.where((p) => p.typeId == typeId).toList();
  final healthFutures =
      filtered.map((p) => ref.watch(plantHealthProvider(p.id).future)).toList();
  final statuses = await Future.wait(healthFutures);
  return List.generate(filtered.length, (i) => (filtered[i], statuses[i]));
});

class PlantListScreen extends ConsumerWidget {
  final String typeId;
  final String? typeName;

  const PlantListScreen({super.key, required this.typeId, this.typeName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final combinedAsync = ref.watch(_plantListWithHealthProvider(typeId));
    return Scaffold(
      appBar: AppBar(title: Text(typeName ?? typeId)),
      body: combinedAsync.when(
        data: (entries) => ListView.builder(
          itemCount: entries.length,
          itemBuilder: (ctx, i) {
            final (plant, health) = entries[i];
            return ListTile(
              leading: CircleAvatar(
                radius: 10,
                backgroundColor: _healthColor(health),
              ),
              title: Text(plant.name),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlantDetailScreen(plantId: plant.id),
                ),
              ),
            );
          },
        ),
        loading: () => const SizedBox.shrink(),
        error: (e, _) => const Text('Failed to load plants'),
      ),
    );
  }

  Color _healthColor(PlantHealthStatus status) {
    switch (status) {
      case PlantHealthStatus.green:
        return Colors.green;
      case PlantHealthStatus.yellow:
        return Colors.yellow;
      case PlantHealthStatus.red:
        return Colors.red;
      case PlantHealthStatus.noData:
        return Colors.grey;
    }
  }
}
