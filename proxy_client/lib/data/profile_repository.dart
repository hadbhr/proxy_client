import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/profile.dart';

/// Reads and writes the profile list + active profile ID to SharedPreferences.
///
/// All methods are async because SharedPreferences I/O is async. Keep
/// callers on the main isolate — the payloads are small YAML strings,
/// not worth spawning a background isolate for.
class ProfileRepository {
  static const _profilesKey = 'profiles_v1';
  static const _activeIdKey = 'active_profile_id';

  // ── Read ────────────────────────────────────────────────────────────────

  Future<List<Profile>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_profilesKey) ?? [];
    return raw
        .map((s) {
          try {
            return Profile.fromJson(
                jsonDecode(s) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<Profile>()
        .toList();
  }

  Future<String?> loadActiveId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeIdKey);
  }

  // ── Write ───────────────────────────────────────────────────────────────

  Future<void> saveAll(List<Profile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = profiles.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList(_profilesKey, raw);
  }

  Future<void> saveActiveId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_activeIdKey);
    } else {
      await prefs.setString(_activeIdKey, id);
    }
  }

  // ── Convenience ─────────────────────────────────────────────────────────

  /// Upserts [profile] in the saved list, then persists.
  Future<void> upsert(Profile profile, List<Profile> currentList) async {
    final updated = [...currentList];
    final idx = updated.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      updated[idx] = profile;
    } else {
      updated.add(profile);
    }
    await saveAll(updated);
  }

  Future<void> delete(String id, List<Profile> currentList) async {
    final updated = currentList.where((p) => p.id != id).toList();
    await saveAll(updated);
  }
}