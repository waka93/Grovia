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
              loading: () => const CircularProgressIndicator(),
              error: (e, _) => Text('Error: $e'),
            ),
            loading: () => const CircularProgressIndicator(),
            error: (e, _) => Text('Error: $e'),
          ),
          const SizedBox(height: 16),
          suggestionsAsync.when(
            data: (suggestions) => _SuggestionsSection(suggestions: suggestions),
            loading: () => const SizedBox.shrink(),
            error: (e, _) => Text('Error: $e'),
          ),
          // M7: Show irrigation override button only when plant has a paired node
          plantAsync.maybeWhen(
            data: (plant) => plant.nodeId.isNotEmpty
                ? _IrrigationButton(
                    plant: plant,
                    irrigating: _irrigating,
                    onTap: () => _onStartWatering(plant),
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
      await client.triggerIrrigation(plant.nodeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Watering started')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start watering: $e')),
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(metric.label)),
          if (threshold != null)
            Text('${threshold.desiredMin}–${threshold.desiredMax}${metric.unit}'),
          const SizedBox(width: 8),
          if (currentValue != null)
            Text('${currentValue}${metric.unit}')
          else
            const Chip(label: Text('No Data')),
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

/// M7: Irrigation override button — only shown when plant has a paired node.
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
        onPressed: irrigating ? null : onTap,
        child: irrigating
            ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text('Starting...'),
                ],
              )
            : const Text('Start Watering'),
      ),
    );
  }
}
