// Behavior: HomeScreen displays plant type icons with count badges;
// types with no plants are not shown; tapping navigates to plant list.
// AC-1, AC-2, PRD US-1, US-2

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/providers/plant_provider.dart';
import 'package:mobile/features/home/home_screen.dart';
import 'package:mobile/features/plants/plant_list_screen.dart';

import 'fakes/fake_plant_data.dart';
import 'helpers/provider_override.dart';

void main() {
  group('HomeScreen', () {
    testWidgets('shows a card for each plant type that has at least one plant', (tester) async {
      final plants = [
        fakePlant(typeId: 'tomato', typeName: 'Tomato'),
        fakePlant(id: 'p2', typeId: 'tomato', typeName: 'Tomato'),
        fakePlant(id: 'p3', typeId: 'basil', typeName: 'Basil'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const HomeScreen(),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
        ],
      ));
      await tester.pump();

      expect(find.text('Tomato'), findsOneWidget);
      expect(find.text('Basil'), findsOneWidget);
    });

    testWidgets('count badge matches the number of plants per type', (tester) async {
      final plants = [
        fakePlant(typeId: 'tomato', typeName: 'Tomato'),
        fakePlant(id: 'p2', typeId: 'tomato', typeName: 'Tomato'),
        fakePlant(id: 'p3', typeId: 'tomato', typeName: 'Tomato'),
      ];

      await tester.pumpWidget(buildWithProviders(
        const HomeScreen(),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
        ],
      ));
      await tester.pump();

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('shows nothing when there are no plants', (tester) async {
      await tester.pumpWidget(buildWithProviders(
        const HomeScreen(),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value([])),
        ],
      ));
      await tester.pump();

      expect(find.byType(Card), findsNothing);
    });

    testWidgets('tapping a type card navigates to PlantListScreen for that type', (tester) async {
      final plants = [fakePlant(typeId: 'tomato', typeName: 'Tomato')];

      await tester.pumpWidget(buildWithProviders(
        const HomeScreen(),
        overrides: [
          plantListProvider.overrideWith((ref) => Future.value(plants)),
        ],
      ));
      await tester.pump();

      await tester.tap(find.text('Tomato'));
      await tester.pumpAndSettle();

      expect(find.byType(PlantListScreen), findsOneWidget);
    });
  });
}
