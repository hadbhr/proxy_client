import 'dart:convert';

import 'package:yaml/yaml.dart';

import '../models/proxy_group.dart';
import '../models/rule.dart';

/// Everything extracted from one Clash/mihomo YAML file.
class ParsedProfile {
  const ParsedProfile({
    required this.groups,
    required this.rules,
    this.proxyNames = const [],
  });

  final List<String> proxyNames;      // individual proxy names (not groups)
  final List<ProxyGroup> groups;
  final List<Rule> rules;
}

/// Parses a raw Clash subscription string.
///
/// Many subscription providers base64-encode the YAML body — this function
/// tries plain YAML first, then falls back to base64 decoding if parsing fails.
ParsedProfile parseClashSubscription(String raw) {
  // Try plain YAML first.
  try {
    return _parseYaml(raw);
  } catch (_) {}

  // Try base64-decoding.
  try {
    final decoded = utf8.decode(base64.decode(raw.trim()));
    return _parseYaml(decoded);
  } catch (_) {}

  // Return empty if both fail — the UI will show an error.
  return const ParsedProfile(groups: [], rules: []);
}

ParsedProfile _parseYaml(String raw) {
  final doc = loadYaml(raw);
  if (doc is! YamlMap) {
    return const ParsedProfile(groups: [], rules: []);
  }

  // --- proxy names (for display only; the Go engine handles the actual objects) ---
  final proxiesYaml = doc['proxies'];
  final proxyNames = <String>[];
  if (proxiesYaml is YamlList) {
    for (final p in proxiesYaml) {
      if (p is YamlMap && p['name'] != null) {
        proxyNames.add(p['name'].toString());
      }
    }
  }

  // --- proxy-groups ---
  final groupsYaml = doc['proxy-groups'];
  final groups = <ProxyGroup>[];
  if (groupsYaml is YamlList) {
    for (final g in groupsYaml) {
      if (g is YamlMap) {
        final members = <String>[];
        final proxiesField = g['proxies'];
        if (proxiesField is YamlList) {
          for (final m in proxiesField) {
            members.add(m.toString());
          }
        }
        groups.add(ProxyGroup(
          name: g['name']?.toString() ?? '',
          type: g['type']?.toString() ?? 'Selector',
          members: members,
        ));
      }
    }
  }

  // --- rules ---
  final rulesYaml = doc['rules'];
  final rules = <Rule>[];
  if (rulesYaml is YamlList) {
    for (final r in rulesYaml) {
      rules.add(Rule.fromString(r.toString()));
    }
  }

  return ParsedProfile(
    proxyNames: proxyNames,
    groups: groups,
    rules: rules,
  );
}