import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/metric_config.dart';
import '../../core/models/plant.dart';
import '../../core/models/sensor_reading.dart';
import '../../core/models/suggestion.dart';
import '../../core/providers/metric_provider.dart';
import '../../core/providers/plant_provider.dart';
import '../../core/providers/reading_provider.dart';
import '../../core/providers/suggestion_provider.dart';

class PlantDetailScreen extends ConsumerWidget {
  final String plantId;

  const PlantDetailScreen({super.key, required this.plantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plantAsync = ref.watch(singlePlantProvider(plantId));
    final metricsAsync = ref.watch(plantMetricsProvider(plantId));
    final readingsAsync = ref.watch(plantReadingsProvider(plantId));
    final suggestionsAsync = ref.watch(suggestionProvider(plantId));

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
        ],
      ),
    );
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
