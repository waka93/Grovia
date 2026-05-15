import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/plant.dart';
import '../../core/providers/hub_provider.dart';
import '../../core/providers/plant_provider.dart';
import '../metrics/metric_manager_screen.dart';
import '../plants/add_plant_flow.dart';
import '../plants/plant_list_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Activate hub-event listener so tombstone events invalidate providers
    ref.watch(hubEventListenerProvider);
    final plantsAsync = ref.watch(plantListProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Grovia'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Manage Metrics',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MetricManagerScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add Plant',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddPlantFlow()),
        ),
        child: const Icon(Icons.add),
      ),
      body: plantsAsync.when(
        data: (plants) => _buildGrid(context, plants),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('Failed to load plants')),
      ),
    );
  }

  Widget _buildGrid(BuildContext context, List<Plant> plants) {
    final byType = <String, List<Plant>>{};
    for (final p in plants) {
      byType.putIfAbsent(p.typeId, () => []).add(p);
    }
    if (byType.isEmpty) return const SizedBox.shrink();

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2),
      itemCount: byType.length,
      itemBuilder: (ctx, i) {
        final typeId = byType.keys.elementAt(i);
        final typePlants = byType[typeId]!;
        return _TypeCard(
          typeId: typeId,
          typeName: typePlants.first.name.replaceAll(RegExp(r'\s*#\d+$'), ''),
          count: typePlants.length,
        );
      },
    );
  }
}

class _TypeCard extends StatelessWidget {
  final String typeId;
  final String typeName;
  final int count;

  const _TypeCard({required this.typeId, required this.typeName, required this.count});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PlantListScreen(typeId: typeId, typeName: typeName)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(typeName, style: Theme.of(context).textTheme.titleMedium),
            Text('$count', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
