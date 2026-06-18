/// Represents one saved Clash/mihomo subscription profile.
class Profile {
  Profile({
    required this.id,
    required this.name,
    required this.url,
    required this.rawYaml,
    this.updatedAt,
  });

  /// Unique identifier — we use DateTime.now().millisecondsSinceEpoch as a
  /// simple ID when creating, so no UUID package is needed.
  final String id;

  /// Display name shown in the UI (user can edit this).
  final String name;

  /// The subscription URL this profile was downloaded from.
  /// Empty string if the profile was added by pasting YAML directly.
  final String url;

  /// The raw YAML text of the Clash config.
  final String rawYaml;

  /// When this profile was last downloaded/updated. Null if never fetched.
  final DateTime? updatedAt;

  Profile copyWith({
    String? name,
    String? url,
    String? rawYaml,
    DateTime? updatedAt,
  }) {
    return Profile(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      rawYaml: rawYaml ?? this.rawYaml,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Serialize to a plain Map so we can store it in SharedPreferences as JSON.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'rawYaml': rawYaml,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  /// Deserialize from the Map stored in SharedPreferences.
  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      id: json['id'] as String,
      name: json['name'] as String,
      url: json['url'] as String? ?? '',
      rawYaml: json['rawYaml'] as String? ?? '',
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }
}