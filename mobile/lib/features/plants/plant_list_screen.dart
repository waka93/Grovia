import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/plant.dart';
import '../../core/providers/health_provider.dart';
import '../../core/providers/plant_provider.dart';
import 'plant_detail_screen.dart';

class PlantListScreen extends ConsumerWidget {
  final String typeId;

  const PlantListScreen({super.key, required this.typeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plantsAsync = ref.watch(plantListProvider);
    return Scaffold(
      appBar: AppBar(title: Text(typeId)),
      body: plantsAsync.when(
        data: (plants) {
          final filtered = plants.where((p) => p.typeId == typeId).toList();
          return ListView.builder(
            itemCount: filtered.length,
            itemBuilder: (ctx, i) {
              final plant = filtered[i];
              return _PlantTile(plant: plant);
            },
          );
        },
        loading: () => const CircularProgressIndicator(),
        error: (e, _) => Text('Error: $e'),
      ),
    );
  }
}

/// M6: ListTile with a colored leading circle (health indicator).
class _PlantTile extends ConsumerWidget {
  final Plant plant;

  const _PlantTile({required this.plant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final healthAsync = ref.watch(plantHealthProvider(plant.id));
    final color = healthAsync.when(
      data: (status) => _healthColor(status),
      loading: () => Colors.grey,
      error: (_, __) => Colors.grey,
    );

    return ListTile(
      leading: CircleAvatar(
        radius: 10,
        backgroundColor: color,
      ),
      title: Text(plant.name),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlantDetailScreen(plantId: plant.id),
        ),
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
