import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Widget buildWithProviders(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      home: child,
      // Disable animations so pumpAndSettle resolves immediately in tests
      theme: ThemeData(useMaterial3: true),
    ),
  );
}
