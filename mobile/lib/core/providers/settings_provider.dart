import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_settings.dart';
import 'hub_provider.dart';

/// B13: Returns the current AppSettings from the hub.
final settingsProvider = FutureProvider<AppSettings>((ref) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getSettings();
});
