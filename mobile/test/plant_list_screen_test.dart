// Behavior: PlantListScreen shows only plants of the given type, each with a
// health-status color indicator. Tapping a plant navigates to PlantDetailScreen.
// AC-2, PRD US-2

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/providers/health_provider.dart';
import 'package:mobile/core/providers/plant_provider.dart';
import 'package:mobile/features/plants/plant_detail_screen.dart';
import 'package:mobile/features/plants/plant_list_screen.dart';

import 'fakes/fake_plant_data.dart';
import 'helpers/provider_override.dart';

void main() {
  group('PlantListScreen', () {
    testWidgets('shows only plants of the specified type', (tester) async {
      final plants = [
        fakePlant(id: 'p1', typeId: 'tomato', typeName: 'Tomato'),
        fakePlant(id: 'p2', typeId: 'basil', typeName: 'Basil'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const PlantListScreen(typeId: 'tomato'),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
          plantHealthProvider('p1').overrideWith(
              (ref) => Future.value(PlantHealthStatus.green)),
        ],
      ));
      await tester.pump();

      expect(find.text('Tomato #1'), findsOneWidget);
      expect(find.text('Basil #1'), findsNothing);
    });

    testWidgets('health indicator is green for a healthy plant', (tester) async {
      final plants = [
        fakePlant(id: 'p1', typeId: 'tomato', typeName: 'Tomato'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const PlantListScreen(typeId: 'tomato'),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
          plantHealthProvider('p1').overrideWith(
              (ref) => Future.value(PlantHealthStatus.green)),
        ],
      ));
      await tester.pump();

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundColor, Colors.green);
    });

    testWidgets('health indicator is red when any metric is out of range',
        (tester) async {
      final plants = [
        fakePlant(id: 'p1', typeId: 'tomato', typeName: 'Tomato'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const PlantListScreen(typeId: 'tomato'),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
          plantHealthProvider('p1').overrideWith(
              (ref) => Future.value(PlantHealthStatus.red)),
        ],
      ));
      await tester.pump();

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundColor, Colors.red);
    });

    testWidgets('tapping a plant row navigates to PlantDetailScreen',
        (tester) async {
      final plants = [
        fakePlant(id: 'p1', typeId: 'tomato', typeName: 'Tomato'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const PlantListScreen(typeId: 'tomato'),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
          plantHealthProvider('p1').overrideWith(
              (ref) => Future.value(PlantHealthStatus.green)),
        ],
      ));
      await tester.pump();

      await tester.tap(find.text('Tomato #1'));
      await tester.pumpAndSettle();

      expect(find.byType(PlantDetailScreen), findsOneWidget);
    });
  });
}
