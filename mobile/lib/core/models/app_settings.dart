enum SuggestionMode { static, gpt }

class AppSettings {
  final SuggestionMode suggestionMode;
  final int irrigationCapSeconds;
  final bool gptApiKeyConfigured;

  const AppSettings({
    required this.suggestionMode,
    required this.irrigationCapSeconds,
    this.gptApiKeyConfigured = false,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        suggestionMode: json['suggestion_mode'] == 'gpt'
            ? SuggestionMode.gpt
            : SuggestionMode.static,
        irrigationCapSeconds: json['irrigation_cap_seconds'] as int,
        gptApiKeyConfigured: () {
          final key = json['gpt_api_key'];
          return key is String && key.isNotEmpty;
        }(),
      );
}
