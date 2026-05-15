import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/providers/metric_provider.dart';
import 'core/providers/plant_provider.dart';
import 'core/providers/reading_provider.dart';
import 'core/providers/suggestion_provider.dart';
import 'features/home/home_screen.dart';

void main() {
  runApp(const ProviderScope(child: GroviaApp()));
}

class GroviaApp extends StatelessWidget {
  const GroviaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Grovia',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.green),
      home: const _LifecycleAwareHome(),
    );
  }
}

/// Wraps HomeScreen with [WidgetsBindingObserver] to disconnect/reconnect the
/// MQTT service on app lifecycle transitions, reducing battery and connection
/// slot usage when the app is backgrounded.
class _LifecycleAwareHome extends ConsumerStatefulWidget {
  const _LifecycleAwareHome();

  @override
  ConsumerState<_LifecycleAwareHome> createState() => _LifecycleAwareHomeState();
}

class _LifecycleAwareHomeState extends ConsumerState<_LifecycleAwareHome>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        ref.read(mqttServiceProvider).valueOrNull?.disconnect();
        break;
      case AppLifecycleState.resumed:
        // ADR-010: full REST refresh to reconcile any events missed while offline
        ref.invalidate(mqttServiceProvider);
        ref.invalidate(plantListProvider);
        ref.invalidate(allMetricsProvider);
        ref.invalidate(plantMetricsProvider);
        ref.invalidate(singlePlantProvider);
        ref.invalidate(plantReadingsProvider);
        ref.invalidate(suggestionProvider);
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => const HomeScreen();
}
