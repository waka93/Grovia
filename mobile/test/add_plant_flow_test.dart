// Behavior: AddPlantFlow guides the user through species search, threshold
// review with source badges, and sensor pairing to create a new plant.
// AC-9, AC-10, US-6

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/models/metric_threshold.dart';
import 'package:mobile/core/models/species_result.dart';
import 'package:mobile/core/providers/node_provider.dart';
import 'package:mobile/core/providers/hub_provider.dart';
import 'package:mobile/core/providers/species_provider.dart';
import 'package:mobile/features/plants/add_plant_flow.dart';

import 'fakes/fake_api_client.dart';
import 'fakes/fake_plant_data.dart';
import 'helpers/provider_override.dart';

void main() {
  group('AddPlantFlow', () {
    testWidgets('initial state shows a species search text field', (tester) async {
      await tester.pumpWidget(buildWithProviders(
        const AddPlantFlow(),
        overrides: [
          speciesSearchProvider.overrideWith((ref, String query) async => []),
        ],
      ));

      expect(find.byType(TextField), findsAtLeast(1));
    });

    testWidgets('typing a species name shows matching results', (tester) async {
      final results = [
        SpeciesResult(
            id: 'sp-1', name: 'Solanum lycopersicum', commonName: 'Tomato'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const AddPlantFlow(),
        overrides: [
          speciesSearchProvider.overrideWith((ref, String query) async =>
              query.isEmpty ? [] : results),
        ],
      ));

      await tester.enterText(find.byType(TextField).first, 'tomato');
      await tester.pump();

      expect(find.text('Solanum lycopersicum'), findsOneWidget);
    });

    testWidgets(
        'selecting a species shows pre-filled thresholds with source badge',
        (tester) async {
      final results = [
        SpeciesResult(
            id: 'sp-1', name: 'Solanum lycopersicum', commonName: 'Tomato'),
      ];
      final conditions = {
        'soil_moisture': MetricThreshold(
            desiredMin: 40, desiredMax: 70, source: 'openplantbook'),
      };

      await tester.pumpWidget(buildWithProviders(
        const AddPlantFlow(),
        overrides: [
          speciesSearchProvider.overrideWith((ref, String query) async =>
              query.isEmpty ? [] : results),
          speciesConditionsProvider
              .overrideWith((ref, String id) async => conditions),
        ],
      ));

      await tester.enterText(find.byType(TextField).first, 'tomato');
      await tester.pump();
      await tester.tap(find.text('Solanum lycopersicum'));
      await tester.pump();

      expect(find.textContaining('40'), findsOneWidget);
      expect(find.textContaining('70'), findsOneWidget);
      expect(find.textContaining('openplantbook'), findsOneWidget);
    });

    testWidgets(
        'manually editing a threshold changes its source badge to manual',
        (tester) async {
      final results = [
        SpeciesResult(
            id: 'sp-1', name: 'Solanum lycopersicum', commonName: 'Tomato'),
      ];
      final conditions = {
        'soil_moisture': MetricThreshold(
            desiredMin: 40, desiredMax: 70, source: 'openplantbook'),
      };

      await tester.pumpWidget(buildWithProviders(
        const AddPlantFlow(),
        overrides: [
          speciesSearchProvider.overrideWith((ref, String query) async =>
              query.isEmpty ? [] : results),
          speciesConditionsProvider
              .overrideWith((ref, String id) async => conditions),
        ],
      ));

      await tester.enterText(find.byType(TextField).first, 'tomato');
      await tester.pump();
      await tester.tap(find.text('Solanum lycopersicum'));
      await tester.pump();

      // Edit the minimum threshold field
      final minField = find.widgetWithText(TextField, '40.0');
      await tester.enterText(minField, '35');
      await tester.pump();

      expect(find.textContaining('manual'), findsOneWidget);
    });

    testWidgets(
        'confirming the plant advances to the sensor-pairing step showing nodes',
        (tester) async {
      final results = [
        SpeciesResult(
            id: 'sp-1', name: 'Solanum lycopersicum', commonName: 'Tomato'),
      ];
      final nodes = [
        fakeSensorNode(id: 'node-1', name: 'Sensor A'),
      ];
      final fakeClient = FakeHubApiClient();

      await tester.pumpWidget(buildWithProviders(
        const AddPlantFlow(),
        overrides: [
          speciesSearchProvider.overrideWith((ref, String query) async =>
              query.isEmpty ? [] : results),
          speciesConditionsProvider
              .overrideWith((ref, String id) async => {}),
          nodeListProvider.overrideWith((ref) async => nodes),
          hubApiClientProvider
              .overrideWith((ref) => Future.value(fakeClient)),
        ],
      ));

      await tester.enterText(find.byType(TextField).first, 'tomato');
      await tester.pump();
      await tester.tap(find.text('Solanum lycopersicum'));
      await tester.pump();

      // Enter plant name and confirm
      await tester.enterText(
          find.widgetWithText(TextField, '').first, 'My Tomato');
      await tester.tap(find.text('Confirm'));
      await tester.pump();

      expect(find.text('Sensor A'), findsOneWidget);
    });

    testWidgets('pairing a sensor node records the pair call', (tester) async {
      final results = [
        SpeciesResult(
            id: 'sp-1', name: 'Solanum lycopersicum', commonName: 'Tomato'),
      ];
      final nodes = [
        fakeSensorNode(id: 'node-1', name: 'Sensor A'),
      ];
      final fakeClient = FakeHubApiClient();

      await tester.pumpWidget(buildWithProviders(
        const AddPlantFlow(),
        overrides: [
          speciesSearchProvider.overrideWith((ref, String query) async =>
              query.isEmpty ? [] : results),
          speciesConditionsProvider
              .overrideWith((ref, String id) async => {}),
          nodeListProvider.overrideWith((ref) async => nodes),
          hubApiClientProvider
              .overrideWith((ref) => Future.value(fakeClient)),
        ],
      ));

      await tester.enterText(find.byType(TextField).first, 'tomato');
      await tester.pump();
      await tester.tap(find.text('Solanum lycopersicum'));
      await tester.pump();

      await tester.enterText(
          find.widgetWithText(TextField, '').first, 'My Tomato');
      await tester.tap(find.text('Confirm'));
      await tester.pump();

      // Pair the node
      await tester.tap(find.text('Sensor A'));
      await tester.pump();
      await tester.tap(find.text('Pair'));
      await tester.pump();

      expect(fakeClient.pairedNodeId, 'node-1');
    });
  });
}
