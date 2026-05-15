class SpeciesResult {
  final String id;
  final String name;
  final String? commonName;

  const SpeciesResult({
    required this.id,
    required this.name,
    this.commonName,
  });

  factory SpeciesResult.fromJson(Map<String, dynamic> json) => SpeciesResult(
        id: json['id'] as String,
        name: json['name'] as String,
        commonName: json['common_name'] as String?,
      );
}
