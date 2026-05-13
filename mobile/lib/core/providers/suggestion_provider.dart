import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/suggestion.dart';
import 'hub_provider.dart';

/// B13: Returns suggestions for a given plant from the hub.
final suggestionProvider = FutureProvider.family<List<Suggestion>, String>((ref, plantId) async {
  final client = await ref.watch(hubApiClientProvider.future);
  return client.getSuggestions(plantId);
});
