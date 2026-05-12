import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/plant_provider.dart';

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
            itemBuilder: (ctx, i) => ListTile(title: Text(filtered[i].name)),
          );
        },
        loading: () => const CircularProgressIndicator(),
        error: (e, _) => Text('Error: $e'),
      ),
    );
  }
}
