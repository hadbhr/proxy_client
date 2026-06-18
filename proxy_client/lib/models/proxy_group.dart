/// Mirrors the JSON shape returned by ClashGetProxies on the Go side.
class ProxyGroup {
  ProxyGroup({
    required this.name,
    required this.type,
    required this.members,
    this.selected,
  });

  final String name;

  /// "Selector", "URLTest", "Fallback", "LoadBalance", etc.
  final String type;

  /// The proxy names that belong to this group.
  final List<String> members;

  /// Currently-active member (only meaningful for Selector/URLTest).
  final String? selected;

  factory ProxyGroup.fromJson(Map<String, dynamic> json) {
    return ProxyGroup(
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? 'Selector',
      members: (json['members'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      selected: json['selected'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        'members': members,
        if (selected != null) 'selected': selected,
      };
}