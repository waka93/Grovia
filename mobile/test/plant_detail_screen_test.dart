// Behavior: PlantDetailScreen renders metric rows dynamically from MetricConfig schema;
// shows current reading alongside desired range; shows suggestion card.
// AC-3, AC-4, AC-5, ADR-011 (schema-driven rendering)

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/metric_config.dart';
import 'package:mobile/core/models/metric_threshold.dart';
import 'package:mobile/core/models/sensor_reading.dart';
import 'package:mobile/core/models/suggestion.dart';
import 'package:mobile/core/providers/metric_provider.dart';
import 'package:mobile/core/providers/plant_provider.dart';
import 'package:mobile/core/providers/reading_provider.dart';
import 'package:mobile/core/providers/suggestion_provider.dart';
import 'package:mobile/features/plants/plant_detail_screen.dart';

import 'fakes/fake_plant_data.dart';
import 'helpers/provider_override.dart';

void main() {
  group('PlantDetailScreen', () {
    testWidgets('renders a row for every MetricConfig returned for the plant', (tester) async {
      final metrics = [
        MetricConfig(id: 'soil_moisture', label: 'Soil Moisture', unit: '%',
            conditionCodes: {'LOW': 'SOIL_DRY', 'HIGH': 'SOIL_WET'}, sensorType: 'capacitive_moisture'),
        MetricConfig(id: 'temperature', label: 'Temperature', unit: '°C',
            conditionCodes: {'HIGH': 'TEMP_HIGH', 'LOW': 'TEMP_LOW'}, sensorType: 'thermometer'),
      ];
      final plant = fakePlant(id: 'p1');

      await tester.pumpWidget(buildWithProviders(
        const PlantDetailScreen(plantId: 'p1'),
        overrides: [
          singlePlantProvider('p1').overrideWith((ref) => Future.value(plant)),
          plantMetricsProvider('p1').overrideWith((ref) => Future.value(metrics)),
          plantReadingsProvider('p1').overrideWith((ref) => Stream.value({})),
          suggestionProvider('p1').overrideWith((ref) => Future.value([])),
        ],
      ));
      await tester.pump();

      expect(find.text('Soil Moisture'), findsOneWidget);
      expect(find.text('Temperature'), findsOneWidget);
    });

    testWidgets('shows current reading value and desired range for each metric', (tester) async {
      final metrics = [
        MetricConfig(id: 'soil_moisture', label: 'Soil Moisture', unit: '%',
            conditionCodes: {'LOW': 'SOIL_DRY'}, sensorType: 'capacitive_moisture'),
      ];
      final plant = fakePlant(
        id: 'p1',
        thresholds: {
          'soil_moisture': MetricThreshold(desiredMin: 40, desiredMax: 70, source: 'manual'),
        },
      );
      final readings = {
        'soil_moisture': SensorReading(
          nodeId: 'node-1', metricId: 'soil_moisture',
          value: 23.0, timestamp: DateTime(2026, 5, 12, 10),
        ),
      };

      await tester.pumpWidget(buildWithProviders(
        const PlantDetailScreen(plantId: 'p1'),
        overrides: [
          singlePlantProvider('p1').overrideWith((ref) => Future.value(plant)),
          plantMetricsProvider('p1').overrideWith((ref) => Future.value(metrics)),
          plantReadingsProvider('p1').overrideWith((ref) => Stream.value(readings)),
          suggestionProvider('p1').overrideWith((ref) => Future.value([])),
        ],
      ));
      await tester.pump();

      expect(find.textContaining('23'), findsOneWidget);  // current value
      expect(find.textContaining('40'), findsOneWidget);  // desired min
      expect(find.textContaining('70'), findsOneWidget);  // desired max
    });

    testWidgets('displays suggestion card text when suggestions are present', (tester) async {
      final plant = fakePlant(id: 'p1');
      final suggestions = [
        Suggestion(
          conditionCode: 'SOIL_DRY',
          text: 'Soil moisture is critically low. Irrigation triggered automatically.',
          severity: MetricStatus.low,
        ),
      ];

      await tester.pumpWidget(buildWithProviders(
        const PlantDetailScreen(plantId: 'p1'),
        overrides: [
          singlePlantProvider('p1').overrideWith((ref) => Future.value(plant)),
          plantMetricsProvider('p1').overrideWith((ref) => Future.value([])),
          plantReadingsProvider('p1').overrideWith((ref) => Stream.value({})),
          suggestionProvider('p1').overrideWith((ref) => Future.value(suggestions)),
        ],
      ));
      await tester.pump();

      expect(find.textContaining('Soil moisture is critically low'), findsOneWidget);
    });

    testWidgets('a brand-new metric type renders without any app code change (schema-driven, AC-5)', (tester) async {
      // Simulate adding a CO2 metric that was never in the original app code
      final metrics = [
        MetricConfig(id: 'co2', label: 'CO₂', unit: 'ppm',
            conditionCodes: {'HIGH': 'CO2_HIGH'}, sensorType: 'co2_sensor'),
      ];
      final plant = fakePlant(id: 'p1');

      await tester.pumpWidget(buildWithProviders(
        const PlantDetailScreen(plantId: 'p1'),
        overrides: [
          singlePlantProvider('p1').overrideWith((ref) => Future.value(plant)),
          plantMetricsProvider('p1').overrideWith((ref) => Future.value(metrics)),
          plantReadingsProvider('p1').overrideWith((ref) => Stream.value({})),
          suggestionProvider('p1').overrideWith((ref) => Future.value([])),
        ],
      ));
      await tester.pump();

      expect(find.text('CO₂'), findsOneWidget);
    });

    testWidgets('shows No Data status chip when a reading is absent for a metric', (tester) async {
      final metrics = [
        MetricConfig(id: 'soil_moisture', label: 'Soil Moisture', unit: '%',
            conditionCodes: {'LOW': 'SOIL_DRY'}, sensorType: 'capacitive_moisture'),
      ];
      final plant = fakePlant(id: 'p1');

      await tester.pumpWidget(buildWithProviders(
        const PlantDetailScreen(plantId: 'p1'),
        overrides: [
          singlePlantProvider('p1').overrideWith((ref) => Future.value(plant)),
          plantMetricsProvider('p1').overrideWith((ref) => Future.value(metrics)),
          plantReadingsProvider('p1').overrideWith((ref) => Stream.value({})),  // no readings
          suggestionProvider('p1').overrideWith((ref) => Future.value([])),
        ],
      ));
      await tester.pump();

      expect(find.textContaining('No Data'), findsOneWidget);
    });
  });
}
