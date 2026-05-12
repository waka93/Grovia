class MetricThreshold {
  final double desiredMin;
  final double desiredMax;
  final String source;

  const MetricThreshold({
    required this.desiredMin,
    required this.desiredMax,
    required this.source,
  });

  factory MetricThreshold.fromJson(Map<String, dynamic> json) => MetricThreshold(
        desiredMin: (json['desired_min'] as num).toDouble(),
        desiredMax: (json['desired_max'] as num).toDouble(),
        source: json['source'] as String,
      );

  Map<String, dynamic> toJson() => {
        'desired_min': desiredMin,
        'desired_max': desiredMax,
        'source': source,
      };
}
