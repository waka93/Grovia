import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/metric_config.dart';
import '../../core/models/plant.dart';
import '../../core/models/sensor_reading.dart';
import '../../core/models/suggestion.dart';
import '../../core/providers/hub_provider.dart';
import '../../core/providers/metric_provider.dart';
import '../../core/providers/plant_provider.dart';
import '../../core/providers/reading_provider.dart';
import '../../core/providers/suggestion_provider.dart';

class PlantDetailScreen extends ConsumerStatefulWidget {
  final String plantId;

  const PlantDetailScreen({super.key, required this.plantId});

  @override
  ConsumerState<PlantDetailScreen> createState() => _PlantDetailScreenState();
}

class _PlantDetailScreenState extends ConsumerState<PlantDetailScreen> {
  bool _irrigating = false;

  @override
  Widget build(BuildContext context) {
    final plantAsync = ref.watch(singlePlantProvider(widget.plantId));
    final metricsAsync = ref.watch(plantMetricsProvider(widget.plantId));
    final readingsAsync = ref.watch(plantReadingsProvider(widget.plantId));
    final suggestionsAsync = ref.watch(suggestionProvider(widget.plantId));

    return Scaffold(
      appBar: AppBar(
        title: plantAsync.maybeWhen(data: (p) => Text(p.name), orElse: () => const Text('')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          metricsAsync.when(
            data: (metrics) => readingsAsync.when(
              data: (readings) => _MetricsSection(
                metrics: metrics,
                readings: readings,
                plant: plantAsync.valueOrNull,
              ),
              loading: () => const SizedBox.shrink(),
              error: (e, _) => const Text('Failed to load readings'),
            ),
            loading: () => const SizedBox.shrink(),
            error: (e, _) => const Text('Failed to load metrics'),
          ),
          const SizedBox(height: 16),
          suggestionsAsync.when(
            data: (suggestions) => _SuggestionsSection(suggestions: suggestions),
            loading: () => const SizedBox.shrink(),
            error: (e, _) => const Text('Failed to load suggestions'),
          ),
          // m7: Show irrigation toggle button only when plant has a paired node
          plantAsync.maybeWhen(
            data: (plant) => plant.nodeId != null && plant.nodeId!.isNotEmpty
                ? _IrrigationButton(
                    plant: plant,
                    irrigating: _irrigating,
                    onTap: () => _irrigating
                        ? _onStopWatering(plant)
                        : _onStartWatering(plant),
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Future<void> _onStartWatering(Plant plant) async {
    setState(() => _irrigating = true);
    try {
      final client = await ref.read(hubApiClientProvider.future);
      await client.triggerIrrigation(plant.nodeId!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Watering started')),
        );
      }
      // m7: keep _irrigating = true so "Stop Watering" is shown
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to start watering')),
        );
      }
      if (mounted) setState(() => _irrigating = false);
    }
  }

  /// m7: Stop active irrigation for the plant's node.
  Future<void> _onStopWatering(Plant plant) async {
    try {
      final client = await ref.read(hubApiClientProvider.future);
      await client.stopIrrigation(plant.nodeId!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Watering stopped')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to stop watering')),
        );
      }
    } finally {
      if (mounted) setState(() => _irrigating = false);
    }
  }
}

class _MetricsSection extends StatelessWidget {
  final List<MetricConfig> metrics;
  final Map<String, SensorReading> readings;
  final Plant? plant;

  const _MetricsSection({
    required this.metrics,
    required this.readings,
    required this.plant,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: metrics.map((m) => _MetricRow(metric: m, reading: readings[m.id], plant: plant)).toList(),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final MetricConfig metric;
  final SensorReading? reading;
  final Plant? plant;

  const _MetricRow({required this.metric, required this.reading, required this.plant});

  @override
  Widget build(BuildContext context) {
    final threshold = plant?.thresholds[metric.id];
    final currentValue = reading?.value;

    Widget statusChip;
    if (currentValue == null) {
      statusChip = const Chip(label: Text('No Data'));
    } else if (threshold == null) {
      statusChip = Chip(label: Text('${currentValue.toStringAsFixed(1)}${metric.unit}'));
    } else if (currentValue < threshold.desiredMin) {
      statusChip = Chip(
        label: Text('Low ${currentValue.toStringAsFixed(1)}${metric.unit}'),
        backgroundColor: Colors.orange.shade100,
      );
    } else if (currentValue > threshold.desiredMax) {
      statusChip = Chip(
        label: Text('High ${currentValue.toStringAsFixed(1)}${metric.unit}'),
        backgroundColor: Colors.red.shade100,
      );
    } else {
      statusChip = Chip(
        label: Text('OK ${currentValue.toStringAsFixed(1)}${metric.unit}'),
        backgroundColor: Colors.green.shade100,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(metric.label)),
          if (threshold != null)
            Text('${threshold.desiredMin}–${threshold.desiredMax}${metric.unit}'),
          const SizedBox(width: 8),
          statusChip,
        ],
      ),
    );
  }
}

class _SuggestionsSection extends StatelessWidget {
  final List<Suggestion> suggestions;

  const _SuggestionsSection({required this.suggestions});

  @override
  Widget build(BuildContext context) {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: suggestions
          .map((s) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(s.text))))
          .toList(),
    );
  }
}

/// m7: Irrigation toggle button — shows "Start Watering" or "Stop Watering"
/// depending on the current irrigation state. Only shown when plant has a paired node.
class _IrrigationButton extends StatelessWidget {
  final Plant plant;
  final bool irrigating;
  final VoidCallback onTap;

  const _IrrigationButton({
    required this.plant,
    required this.irrigating,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: ElevatedButton(
        onPressed: onTap,
        child: irrigating
            ? const Text('Stop Watering')
            : const Text('Start Watering'),
      ),
    );
  }
}
