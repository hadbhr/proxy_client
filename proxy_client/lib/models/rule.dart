/// Represents a single Clash routing rule, e.g. "DOMAIN-SUFFIX,google.com,PROXY".
class Rule {
  Rule({
    required this.type,
    required this.payload,
    required this.target,
  });

  /// e.g. DOMAIN-SUFFIX, IP-CIDR, GEOIP, MATCH, RULE-SET …
  final String type;

  /// e.g. "google.com" or "1.1.1.0/24" — empty for MATCH rules.
  final String payload;

  /// The proxy group name or DIRECT / REJECT.
  final String target;

  /// Parses one line from the YAML rules list, e.g.
  ///   "DOMAIN-SUFFIX,google.com,PROXY"
  ///   "MATCH,DIRECT"           (two parts — no payload)
  factory Rule.fromString(String raw) {
    final parts = raw.split(',');
    if (parts.length == 3) {
      return Rule(type: parts[0].trim(), payload: parts[1].trim(), target: parts[2].trim());
    } else if (parts.length == 2) {
      // MATCH,DIRECT style
      return Rule(type: parts[0].trim(), payload: '', target: parts[1].trim());
    }
    // Fallback for malformed lines — keep the raw text so it isn't silently dropped.
    return Rule(type: raw, payload: '', target: '');
  }

  /// Serialize back to the "TYPE,payload,TARGET" string for YAML output.
  @override
  String toString() {
    if (payload.isEmpty) return '$type,$target';
    return '$type,$payload,$target';
  }
}