// Behavior: SettingsScreen — suggestion engine toggle persists;
// switching to AI without API key shows error (AC-14, AC-15, AC-17, ADR-007)

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/models/app_settings.dart';
import 'package:mobile/core/providers/settings_provider.dart';
import 'package:mobile/features/settings/settings_screen.dart';

import 'helpers/provider_override.dart';

void main() {
  group('SettingsScreen', () {
    testWidgets('shows current suggestion mode on load', (tester) async {
      final settings = AppSettings(
        suggestionMode: SuggestionMode.static,
        irrigationCapSeconds: 300,
        gptApiKeyConfigured: false,
      );

      await tester.pumpWidget(buildWithProviders(
        const SettingsScreen(),
        overrides: [settingsProvider.overrideWith((ref) => Future.value(settings))],
      ));
      await tester.pump();

      expect(find.text('Static'), findsOneWidget);
    });

    testWidgets('toggling to AI mode when key is configured does not show error', (tester) async {
      final settings = AppSettings(
        suggestionMode: SuggestionMode.static,
        irrigationCapSeconds: 300,
        gptApiKeyConfigured: true,
      );

      await tester.pumpWidget(buildWithProviders(
        const SettingsScreen(),
        overrides: [settingsProvider.overrideWith((ref) => Future.value(settings))],
      ));
      await tester.pump();

      await tester.tap(find.byKey(const Key('suggestion_mode_toggle')));
      await tester.pump();

      expect(find.textContaining('API key'), findsNothing);
      expect(find.text('AI (GPT)'), findsOneWidget);
    });

    testWidgets('toggling to AI mode without API key shows error prompt (AC-17)', (tester) async {
      final settings = AppSettings(
        suggestionMode: SuggestionMode.static,
        irrigationCapSeconds: 300,
        gptApiKeyConfigured: false,
      );

      await tester.pumpWidget(buildWithProviders(
        const SettingsScreen(),
        overrides: [settingsProvider.overrideWith((ref) => Future.value(settings))],
      ));
      await tester.pump();

      await tester.tap(find.byKey(const Key('suggestion_mode_toggle')));
      await tester.pump();

      expect(find.textContaining('API key'), findsOneWidget);
    });

    testWidgets('AI mode is displayed when settings load with gpt mode already set', (tester) async {
      final settings = AppSettings(
        suggestionMode: SuggestionMode.gpt,
        irrigationCapSeconds: 300,
        gptApiKeyConfigured: true,
      );

      await tester.pumpWidget(buildWithProviders(
        const SettingsScreen(),
        overrides: [settingsProvider.overrideWith((ref) => Future.value(settings))],
      ));
      await tester.pump();

      expect(find.text('AI (GPT)'), findsOneWidget);
    });
  });
}
