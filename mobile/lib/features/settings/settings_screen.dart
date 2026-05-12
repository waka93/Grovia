import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/app_settings.dart';
import '../../core/providers/settings_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  SuggestionMode? _mode;
  String? _apiKeyError;

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.when(
        data: (settings) {
          _mode ??= settings.suggestionMode;
          return _buildBody(settings);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildBody(AppSettings settings) {
    final current = _mode ?? settings.suggestionMode;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            current == SuggestionMode.gpt ? 'AI (GPT)' : 'Static',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            key: const Key('suggestion_mode_toggle'),
            onPressed: () => _onToggle(settings),
            child: Text(current == SuggestionMode.gpt ? 'Switch to Static' : 'Switch to AI (GPT)'),
          ),
          if (_apiKeyError != null) ...[
            const SizedBox(height: 12),
            Text(_apiKeyError!, style: const TextStyle(color: Colors.red)),
          ],
        ],
      ),
    );
  }

  void _onToggle(AppSettings settings) {
    final current = _mode ?? settings.suggestionMode;
    if (current == SuggestionMode.static) {
      if (!settings.gptApiKeyConfigured) {
        setState(() {
          _apiKeyError = 'No API key configured. Please add your OpenAI API key in settings.';
        });
        return;
      }
      setState(() {
        _mode = SuggestionMode.gpt;
        _apiKeyError = null;
      });
    } else {
      setState(() {
        _mode = SuggestionMode.static;
        _apiKeyError = null;
      });
    }
  }
}
