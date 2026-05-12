import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/suggestion.dart';

final suggestionProvider = FutureProvider.family<List<Suggestion>, String>((ref, plantId) async {
  throw UnimplementedError('HubApiClient not wired in this provider stub');
});
