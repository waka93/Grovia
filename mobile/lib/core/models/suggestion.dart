enum MetricStatus { ok, low, high, critical, noData }

class Suggestion {
  final String? conditionCode;
  final String text;
  final MetricStatus severity;

  const Suggestion({
    this.conditionCode,
    required this.text,
    required this.severity,
  });

  factory Suggestion.fromJson(Map<String, dynamic> json) => Suggestion(
        conditionCode: json['condition_code'] as String?,
        text: json['message'] as String,
        severity: _parseSeverity(json['severity'] as String),
      );

  static MetricStatus _parseSeverity(String s) {
    switch (s) {
      case 'low':
        return MetricStatus.low;
      case 'high':
        return MetricStatus.high;
      case 'critical':
        return MetricStatus.critical;
      default:
        return MetricStatus.ok;
    }
  }
}
