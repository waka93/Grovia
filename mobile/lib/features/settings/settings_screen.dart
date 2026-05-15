import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/models/app_settings.dart';
import '../../core/providers/hub_provider.dart';
import '../../core/providers/settings_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  SuggestionMode? _mode;
  String? _apiKeyError;

  // mn2: controller for GPT API key input
  final _apiKeyController = TextEditingController();
  bool _savingApiKey = false;

  // ADR-008: manual hub URL override
  final _hubUrlController = TextEditingController();
  bool _savingHubUrl = false;

  @override
  void initState() {
    super.initState();
    _loadManualHubUrl();
  }

  Future<void> _loadManualHubUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString(kManualHubUrlKey) ?? '';
    if (mounted) _hubUrlController.text = url;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _hubUrlController.dispose();
    super.dispose();
  }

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
        error: (e, _) => const Center(child: Text('Failed to load settings')),
      ),
    );
  }

  Widget _buildBody(AppSettings settings) {
    final current = _mode ?? settings.suggestionMode;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Suggestion Mode', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(
              current == SuggestionMode.gpt ? 'AI (GPT)' : 'Static',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              key: const Key('suggestion_mode_toggle'),
              onPressed: () async => _onToggle(settings),
              child: Text(current == SuggestionMode.gpt ? 'Switch to Static' : 'Switch to AI (GPT)'),
            ),
            if (_apiKeyError != null) ...[
              const SizedBox(height: 12),
              Text(_apiKeyError!, style: const TextStyle(color: Colors.red)),
            ],
            // mn2: GPT API key password field
            const SizedBox(height: 24),
            Text('GPT API Key', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: settings.gptApiKeyConfigured ? '(key already set — enter to replace)' : 'sk-...',
                border: const OutlineInputBorder(),
                suffixIcon: _savingApiKey
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
              ),
              onSubmitted: (_) => _saveApiKey(),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _savingApiKey ? null : _saveApiKey,
              child: const Text('Save API Key'),
            ),
            // ADR-008: manual hub URL override for mDNS-fallback
            const SizedBox(height: 24),
            Text('Hub URL (manual override)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Leave blank to use mDNS discovery. Example: http://192.168.1.100:8000',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _hubUrlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                hintText: 'http://192.168.1.x:8000',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _savingHubUrl ? null : _saveHubUrl,
              child: const Text('Save Hub URL'),
            ),
          ],
        ),
      ),
    );
  }

  // B5: make _onToggle async and persist the new mode to the hub
  Future<void> _onToggle(AppSettings settings) async {
    final current = _mode ?? settings.suggestionMode;
    SuggestionMode newMode;
    if (current == SuggestionMode.static) {
      if (!settings.gptApiKeyConfigured) {
        setState(() {
          _apiKeyError = 'No API key configured. Please add your OpenAI API key in settings.';
        });
        return;
      }
      newMode = SuggestionMode.gpt;
    } else {
      newMode = SuggestionMode.static;
    }

    setState(() {
      _mode = newMode;
      _apiKeyError = null;
    });

    // B5: persist the new mode to the hub (following the _saveApiKey pattern)
    try {
      final client = await ref.read(hubApiClientProvider.future);
      await client.updateSettings({'suggestion_mode': newMode.name});
      ref.invalidate(settingsProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save suggestion mode')),
        );
      }
    }
  }

  /// mn2: Submits the GPT API key to the hub via PUT /api/settings.
  Future<void> _saveApiKey() async {
    final key = _apiKeyController.text.trim();
    if (key.isEmpty) return;

    setState(() => _savingApiKey = true);
    try {
      final client = await ref.read(hubApiClientProvider.future);
      await client.updateSettings({'gpt_api_key': key});
      // Invalidate settings cache so gptApiKeyConfigured updates
      ref.invalidate(settingsProvider);
      _apiKeyController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('API key saved successfully')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save API key')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingApiKey = false);
    }
  }

  /// ADR-008: Persists the manual hub URL override and triggers re-discovery.
  Future<void> _saveHubUrl() async {
    setState(() => _savingHubUrl = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final url = _hubUrlController.text.trim();
      if (url.isEmpty) {
        await prefs.remove(kManualHubUrlKey);
      } else {
        final parsed = Uri.tryParse(url);
        if (parsed == null || !['http', 'https'].contains(parsed.scheme)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Invalid URL: must start with http:// or https://')),
            );
          }
          return;
        }
        await prefs.setString(kManualHubUrlKey, url);
      }
      // Force hubInfoProvider to re-evaluate with the new URL
      ref.invalidate(hubInfoProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(url.isEmpty ? 'Manual hub URL cleared' : 'Hub URL saved')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save hub URL')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingHubUrl = false);
    }
  }
}
