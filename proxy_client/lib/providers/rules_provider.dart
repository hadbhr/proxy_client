import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../models/rule.dart';
import '../providers/profiles_provider.dart';

/// Holds the rules currently being edited (loaded from the active profile).
class RulesState {
  const RulesState({
    this.rules = const [],
    this.isDirty = false,
    this.error,
  });

  final List<Rule> rules;

  /// True when the user has made unsaved changes.
  final bool isDirty;
  final String? error;

  RulesState copyWith({
    List<Rule>? rules,
    bool? isDirty,
    String? error,
    bool clearError = false,
  }) {
    return RulesState(
      rules: rules ?? this.rules,
      isDirty: isDirty ?? this.isDirty,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class RulesNotifier extends Notifier<RulesState> {
  @override
  RulesState build() {
    // Load rules from the currently active profile on first build.
    final profilesAsync = ref.watch(profilesProvider);
    final activeProfile = profilesAsync.valueOrNull?.activeProfile;
    if (activeProfile == null) return const RulesState();

    // Parse rules from the raw YAML.
    try {
      final editor = YamlEditor(activeProfile.rawYaml);
      final doc = editor.parseAt([]);
      final rawRules = doc.value['rules'] as List? ?? [];
      final rules = rawRules.map((r) => Rule.fromString(r.toString())).toList();
      return RulesState(rules: rules);
    } catch (e) {
      return RulesState(error: e.toString());
    }
  }

  void addRule(Rule rule) {
    final updated = [...state.rules, rule];
    state = state.copyWith(rules: updated, isDirty: true);
  }

  void deleteRule(int index) {
    final updated = [...state.rules]..removeAt(index);
    state = state.copyWith(rules: updated, isDirty: true);
  }

  void reorderRule(int oldIndex, int newIndex) {
    final updated = [...state.rules];
    final item = updated.removeAt(oldIndex);
    final insertAt = newIndex > oldIndex ? newIndex - 1 : newIndex;
    updated.insert(insertAt, item);
    state = state.copyWith(rules: updated, isDirty: true);
  }

  void updateRule(int index, Rule rule) {
    final updated = [...state.rules];
    updated[index] = rule;
    state = state.copyWith(rules: updated, isDirty: true);
  }

  /// Writes the edited rules back into the active profile's YAML using
  /// yaml_edit (which preserves comments and formatting of other sections).
  Future<void> save() async {
    final profilesAsync = ref.read(profilesProvider);
    final activeProfile = profilesAsync.valueOrNull?.activeProfile;
    if (activeProfile == null) return;

    try {
      final editor = YamlEditor(activeProfile.rawYaml);
      // Replace just the 'rules' key — all other keys stay untouched.
      editor.update(['rules'], state.rules.map((r) => r.toString()).toList());
      final updatedYaml = editor.toString();

      // Persist back through the profiles provider.
      await ref.read(profilesProvider.notifier).addFromYaml(
            updatedYaml,
            activeProfile.name,
          );
      state = state.copyWith(isDirty: false, clearError: true);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  void discardChanges() {
    // Rebuild from the provider — re-reads from the saved profile.
    ref.invalidateSelf();
  }
}

final rulesProvider =
    NotifierProvider<RulesNotifier, RulesState>(RulesNotifier.new);