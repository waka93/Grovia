export 'package:flutter/material.dart' show TextField;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/metric_threshold.dart';
import '../../core/models/sensor_node.dart';
import '../../core/models/species_result.dart';
import '../../core/providers/hub_provider.dart';
import '../../core/providers/node_provider.dart';
import '../../core/providers/species_provider.dart';

class AddPlantFlow extends ConsumerStatefulWidget {
  const AddPlantFlow({super.key});

  @override
  ConsumerState<AddPlantFlow> createState() => _AddPlantFlowState();
}

class _AddPlantFlowState extends ConsumerState<AddPlantFlow> {
  int _step = 0;

  // Step 1
  final _searchController = TextEditingController();
  String _currentQuery = '';

  // Step 2
  SpeciesResult? _selectedSpecies;
  Map<String, MetricThreshold> _conditions = {};
  final _plantNameController = TextEditingController();
  // metricId → {min: controller, max: controller, source: String}
  final Map<String, _ThresholdEntry> _thresholdEntries = {};

  // Step 3
  String? _createdPlantId;
  SensorNode? _selectedNode;
  bool _isConfirming = false;
  bool _isPairing = false;

  @override
  void dispose() {
    _searchController.dispose();
    _plantNameController.dispose();
    for (final e in _thresholdEntries.values) {
      e.minController.dispose();
      e.maxController.dispose();
    }
    super.dispose();
  }

  Future<void> _onSpeciesSelected(SpeciesResult species) async {
    final conditions =
        await ref.read(speciesConditionsProvider(species.id).future);
    if (!mounted) return;
    setState(() {
      _selectedSpecies = species;
      _conditions = conditions;
      _thresholdEntries.clear();
      for (final entry in conditions.entries) {
        _thresholdEntries[entry.key] = _ThresholdEntry(
          minController:
              TextEditingController(text: entry.value.desiredMin.toString()),
          maxController:
              TextEditingController(text: entry.value.desiredMax.toString()),
          source: entry.value.source,
        );
      }
      _step = 1;
    });
  }

  Future<void> _onConfirm() async {
    if (_isConfirming) return;
    if (_plantNameController.text.trim().isEmpty) return;
    setState(() => _isConfirming = true);
    try {
      final client = await ref.read(hubApiClientProvider.future);
      final thresholds = <String, Map<String, dynamic>>{};
      for (final entry in _thresholdEntries.entries) {
        final min = double.tryParse(entry.value.minController.text);
        final max = double.tryParse(entry.value.maxController.text);
        if (min == null || max == null || min < 0 || max <= min) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Invalid threshold values')),
            );
          }
          return;
        }
        thresholds[entry.key] = {
          'desired_min': min,
          'desired_max': max,
          'source': entry.value.source,
        };
      }
      final rawTypeName = _selectedSpecies?.commonName ?? _selectedSpecies?.name ?? '';
      final typeId = rawTypeName
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final plant = await client.createPlant({
        'name': _plantNameController.text,
        'species_id': _selectedSpecies?.id ?? '',
        'species_name': _selectedSpecies?.name ?? '',
        'type_id': typeId.isNotEmpty ? typeId : (_selectedSpecies?.id ?? ''),
        'thresholds': thresholds,
      });
      if (!mounted) return;
      setState(() {
        _createdPlantId = plant.id;
        _step = 2;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to create plant')),
        );
      }
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  Future<void> _onPair(SensorNode node) async {
    if (_isPairing) return;
    setState(() => _isPairing = true);
    try {
      final client = await ref.read(hubApiClientProvider.future);
      if (_createdPlantId != null) {
        await client.pairNode(node.id, _createdPlantId!);
      }
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to pair sensor')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPairing = false);
    }
  }

  void _onSkip() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Plant')),
      body: IndexedStack(
        index: _step,
        children: [
          _buildStep1(),
          _buildStep2(),
          _buildStep3(),
        ],
      ),
    );
  }

  Widget _buildStep1() {
    final resultsAsync =
        ref.watch(speciesSearchProvider(_currentQuery));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            decoration: const InputDecoration(labelText: 'Search species'),
            onChanged: (value) {
              // Pre-warm the provider before marking the widget dirty so the
              // results are available in the same pump cycle.
              if (value.isNotEmpty) {
                ref.read(speciesSearchProvider(value).future).ignore();
              }
              setState(() => _currentQuery = value);
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: resultsAsync.when(
              data: (results) => ListView(
                children: results
                    .map((r) => ListTile(
                          title: Text(r.name),
                          subtitle:
                              r.commonName != null ? Text(r.commonName!) : null,
                          onTap: () => _onSpeciesSelected(r),
                        ))
                    .toList(),
              ),
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => const Text('Failed to load'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _plantNameController,
            maxLength: 128,
            decoration: const InputDecoration(labelText: 'Plant name'),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: _thresholdEntries.entries.map((entry) {
                final metricId = entry.key;
                final e = entry.value;
                return _ThresholdRow(
                  metricId: metricId,
                  entry: e,
                  onChanged: () => setState(() => e.source = 'manual'),
                );
              }).toList(),
            ),
          ),
          ElevatedButton(
            onPressed: _onConfirm,
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3() {
    final nodesAsync = ref.watch(nodeListProvider);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: nodesAsync.when(
              data: (nodes) => ListView(
                children: nodes
                    .map((node) => ListTile(
                          title: Text(node.name),
                          onTap: () => setState(() => _selectedNode = node),
                          selected: _selectedNode?.id == node.id,
                          trailing: TextButton(
                            onPressed: () => _onPair(node),
                            child: const Text('Pair'),
                          ),
                        ))
                    .toList(),
              ),
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => const Text('Failed to load'),
            ),
          ),
          TextButton(
            onPressed: _onSkip,
            child: const Text('Skip'),
          ),
        ],
      ),
    );
  }
}

class _ThresholdEntry {
  final TextEditingController minController;
  final TextEditingController maxController;
  String source;

  _ThresholdEntry({
    required this.minController,
    required this.maxController,
    required this.source,
  });
}

class _ThresholdRow extends StatelessWidget {
  final String metricId;
  final _ThresholdEntry entry;
  final VoidCallback onChanged;

  const _ThresholdRow({
    required this.metricId,
    required this.entry,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(metricId),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: entry.minController,
              onChanged: (_) => onChanged(),
              decoration: const InputDecoration(labelText: 'Min'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: entry.maxController,
              onChanged: (_) => onChanged(),
              decoration: const InputDecoration(labelText: 'Max'),
            ),
          ),
          const SizedBox(width: 8),
          Chip(label: Text(entry.source)),
        ],
      ),
    );
  }
}
