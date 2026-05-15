import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/hub_provider.dart';
import '../../core/providers/metric_provider.dart';

class MetricManagerScreen extends ConsumerStatefulWidget {
  const MetricManagerScreen({super.key});

  @override
  ConsumerState<MetricManagerScreen> createState() =>
      _MetricManagerScreenState();
}

class _MetricManagerScreenState extends ConsumerState<MetricManagerScreen> {
  final _labelController = TextEditingController();
  final _idController = TextEditingController();
  final _unitController = TextEditingController();
  final _sensorTypeController = TextEditingController();
  bool _isAdding = false;

  @override
  void dispose() {
    _labelController.dispose();
    _idController.dispose();
    _unitController.dispose();
    _sensorTypeController.dispose();
    super.dispose();
  }

  Future<void> _onDelete(String metricId) async {
    try {
      final client = await ref.read(hubApiClientProvider.future);
      await client.deleteMetric(metricId);
      ref.invalidate(allMetricsProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete metric')),
        );
      }
    }
  }

  void _openAddSheet() {
    _labelController.clear();
    _idController.clear();
    _unitController.clear();
    _sensorTypeController.clear();

    showDialog<void>(
      context: context,
      builder: (ctx) => _AddMetricSheet(
        labelController: _labelController,
        idController: _idController,
        unitController: _unitController,
        sensorTypeController: _sensorTypeController,
        onAdd: () => _onAdd(ctx),
      ),
    );
  }

  Future<void> _onAdd(BuildContext sheetContext) async {
    if (_isAdding) return;
    if (_idController.text.trim().isEmpty) return;
    setState(() => _isAdding = true);
    try {
      final client = await ref.read(hubApiClientProvider.future);
      await client.createMetric({
        'label': _labelController.text,
        'id': _idController.text,
        'unit': _unitController.text,
        'sensor_type': _sensorTypeController.text,
        'condition_codes': const <String, String>{},
      });
      ref.invalidate(allMetricsProvider);
      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to add metric')),
        );
      }
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final metricsAsync = ref.watch(allMetricsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Metrics'),
        actions: [
          IconButton(
            tooltip: 'Add Metric',
            icon: const Icon(Icons.add),
            onPressed: _openAddSheet,
          ),
        ],
      ),
      body: metricsAsync.when(
        data: (metrics) => ListView.builder(
          itemCount: metrics.length,
          itemBuilder: (ctx, i) {
            final metric = metrics[i];
            return ListTile(
              title: Text(metric.label),
              trailing: IconButton(
                tooltip: 'Delete ${metric.label}',
                icon: const Icon(Icons.delete),
                onPressed: () => _onDelete(metric.id),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('Failed to load metrics')),
      ),
    );
  }
}

class _AddMetricSheet extends StatelessWidget {
  final TextEditingController labelController;
  final TextEditingController idController;
  final TextEditingController unitController;
  final TextEditingController sensorTypeController;
  final VoidCallback onAdd;

  const _AddMetricSheet({
    required this.labelController,
    required this.idController,
    required this.unitController,
    required this.sensorTypeController,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: labelController,
            maxLength: 128,
            decoration: const InputDecoration(labelText: 'Label'),
          ),
          TextField(
            controller: idController,
            maxLength: 64,
            decoration: const InputDecoration(labelText: 'ID'),
          ),
          TextField(
            controller: unitController,
            maxLength: 16,
            decoration: const InputDecoration(labelText: 'Unit'),
          ),
          TextField(
            controller: sensorTypeController,
            maxLength: 64,
            decoration: const InputDecoration(labelText: 'Sensor Type'),
          ),
        ],
      ),
      actions: [
        ElevatedButton(
          onPressed: onAdd,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
