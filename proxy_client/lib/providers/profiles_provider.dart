import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/profile_repository.dart';
import '../models/profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

/// Holds the full list of saved profiles + which one is active.
class ProfilesState {
  const ProfilesState({
    this.profiles = const [],
    this.activeId,
    this.isLoading = false,
    this.error,
  });

  final List<Profile> profiles;
  final String? activeId;
  final bool isLoading;
  final String? error;

  Profile? get activeProfile =>
      activeId == null ? null : profiles.cast<Profile?>().firstWhere(
            (p) => p?.id == activeId,
            orElse: () => null,
          );

  ProfilesState copyWith({
    List<Profile>? profiles,
    String? activeId,
    bool clearActiveId = false,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ProfilesState(
      profiles: profiles ?? this.profiles,
      activeId: clearActiveId ? null : (activeId ?? this.activeId),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ProfilesNotifier extends AsyncNotifier<ProfilesState> {
  @override
  Future<ProfilesState> build() async {
    final repo = ref.read(profileRepositoryProvider);
    final profiles = await repo.loadAll();
    final activeId = await repo.loadActiveId();
    return ProfilesState(profiles: profiles, activeId: activeId);
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  /// Download a Clash YAML from [url] and save it as a new profile.
  Future<void> addFromUrl(String url, String name) async {
    state = const AsyncLoading();
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final yaml = response.body;
      final profile = Profile(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name.isEmpty ? Uri.parse(url).host : name,
        url: url,
        rawYaml: yaml,
        updatedAt: DateTime.now(),
      );
      final current = state.valueOrNull ?? const ProfilesState();
      final repo = ref.read(profileRepositoryProvider);
      await repo.upsert(profile, current.profiles);
      final updated = [...current.profiles, profile];
      state = AsyncData(current.copyWith(profiles: updated, clearError: true));
    } catch (e) {
      final current = state.valueOrNull ?? const ProfilesState();
      state = AsyncData(current.copyWith(error: e.toString()));
    }
  }

  /// Save a profile pasted directly as YAML text.
  Future<void> addFromYaml(String yaml, String name) async {
    final profile = Profile(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.isEmpty ? 'Profile ${DateTime.now().millisecondsSinceEpoch}' : name,
      url: '',
      rawYaml: yaml,
      updatedAt: DateTime.now(),
    );
    final current = state.valueOrNull ?? const ProfilesState();
    final repo = ref.read(profileRepositoryProvider);
    await repo.upsert(profile, current.profiles);
    state = AsyncData(current.copyWith(profiles: [...current.profiles, profile]));
  }

  Future<void> deleteProfile(String id) async {
    final current = state.valueOrNull ?? const ProfilesState();
    final repo = ref.read(profileRepositoryProvider);
    await repo.delete(id, current.profiles);
    final updated = current.profiles.where((p) => p.id != id).toList();
    final newActiveId = current.activeId == id ? null : current.activeId;
    await repo.saveActiveId(newActiveId);
    state = AsyncData(current.copyWith(
      profiles: updated,
      clearActiveId: newActiveId == null,
    ));
  }

  Future<void> setActiveProfile(String id) async {
    final current = state.valueOrNull ?? const ProfilesState();
    final repo = ref.read(profileRepositoryProvider);
    await repo.saveActiveId(id);
    state = AsyncData(current.copyWith(activeId: id));
  }

  /// Re-download the YAML for a profile that has a URL.
  Future<void> refreshProfile(String id) async {
    final current = state.valueOrNull ?? const ProfilesState();
    final profile = current.profiles.firstWhere((p) => p.id == id);
    if (profile.url.isEmpty) return;
    try {
      final response = await http.get(Uri.parse(profile.url));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      final updated = profile.copyWith(
        rawYaml: response.body,
        updatedAt: DateTime.now(),
      );
      final repo = ref.read(profileRepositoryProvider);
      await repo.upsert(updated, current.profiles);
      final updatedList = current.profiles.map((p) => p.id == id ? updated : p).toList();
      state = AsyncData(current.copyWith(profiles: updatedList));
    } catch (e) {
      state = AsyncData(current.copyWith(error: e.toString()));
    }
  }
}

final profilesProvider =
    AsyncNotifierProvider<ProfilesNotifier, ProfilesState>(ProfilesNotifier.new);