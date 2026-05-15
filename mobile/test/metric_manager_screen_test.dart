// Behavior: MetricManagerScreen lists all hub metric types; lets users add new
// metrics and delete existing ones — no code deployment required.
// AC-12, AC-13, US-8, US-9

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/models/metric_config.dart';
import 'package:mobile/core/providers/hub_provider.dart';
import 'package:mobile/core/providers/metric_provider.dart';
import 'package:mobile/features/metrics/metric_manager_screen.dart';

import 'fakes/fake_api_client.dart';
import 'helpers/provider_override.dart';

void main() {
  group('MetricManagerScreen', () {
    testWidgets('shows all metric types returned by the hub', (tester) async {
      final metrics = [
        MetricConfig(
            id: 'soil_moisture',
            label: 'Soil Moisture',
            unit: '%',
            conditionCodes: const {'LOW': 'SOIL_DRY'},
            sensorType: 'capacitive_moisture'),
        MetricConfig(
            id: 'temperature',
            label: 'Temperature',
            unit: '°C',
            conditionCodes: const {'HIGH': 'TEMP_HIGH'},
            sensorType: 'thermometer'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const MetricManagerScreen(),
        overrides: [
          allMetricsProvider.overrideWith((ref) => Future.value(metrics)),
        ],
      ));
      await tester.pump();

      expect(find.text('Soil Moisture'), findsOneWidget);
      expect(find.text('Temperature'), findsOneWidget);
    });

    testWidgets('tapping delete on a metric records the delete call',
        (tester) async {
      final metrics = [
        MetricConfig(
            id: 'soil_moisture',
            label: 'Soil Moisture',
            unit: '%',
            conditionCodes: const {},
            sensorType: 'capacitive_moisture'),
      ];
      final fakeClient = FakeHubApiClient();

      await tester.pumpWidget(buildWithProviders(
        const MetricManagerScreen(),
        overrides: [
          allMetricsProvider.overrideWith((ref) => Future.value(metrics)),
          hubApiClientProvider
              .overrideWith((ref) => Future.value(fakeClient)),
        ],
      ));
      await tester.pump();

      await tester.tap(find.byTooltip('Delete Soil Moisture'));
      await tester.pump();

      expect(fakeClient.deletedMetricId, 'soil_moisture');
    });

    testWidgets('tapping the add button opens the add-metric form',
        (tester) async {
      await tester.pumpWidget(buildWithProviders(
        const MetricManagerScreen(),
        overrides: [
          allMetricsProvider.overrideWith((ref) => Future.value([])),
        ],
      ));
      await tester.pump();

      await tester.tap(find.byTooltip('Add Metric'));
      await tester.pump();

      // Form should expose text fields
      expect(find.byType(TextField), findsAtLeast(2));
    });

    testWidgets('submitting the add-metric form records the create call',
        (tester) async {
      final fakeClient = FakeHubApiClient();

      await tester.pumpWidget(buildWithProviders(
        const MetricManagerScreen(),
        overrides: [
          allMetricsProvider.overrideWith((ref) => Future.value([])),
          hubApiClientProvider
              .overrideWith((ref) => Future.value(fakeClient)),
        ],
      ));
      await tester.pump();

      await tester.tap(find.byTooltip('Add Metric'));
      await tester.pump();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'CO₂');        // label
      await tester.enterText(fields.at(1), 'co2');        // id
      await tester.enterText(fields.at(2), 'ppm');        // unit
      await tester.enterText(fields.at(3), 'co2_sensor'); // sensorType
      await tester.pump();

      await tester.tap(find.text('Add'));
      await tester.pump();

      expect(fakeClient.createdMetricLabel, 'CO₂');
    });
  });
}
