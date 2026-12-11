import 'dart:convert';
import 'combat_effect.dart';
import 'stat_modifier_context.dart';

/// Versioned selection snapshot. Never stores calculated bonus values.
class LoadoutModifierState {
  static const formatVersion = 1;
  final Map<String, bool> modifierOverrides;
  final Map<String, int> combatEffectStacks;
  final ShieldTechChoice shieldTechChoice;

  LoadoutModifierState({Map<String, bool> modifierOverrides = const {},
    Map<String, int> combatEffectStacks = const {},
    this.shieldTechChoice = ShieldTechChoice.none})
      : modifierOverrides = Map.unmodifiable(modifierOverrides),
        combatEffectStacks = Map.unmodifiable(combatEffectStacks);

  factory LoadoutModifierState.capture(StatModifierContext modifiers,
      CombatEffectContext combat) => LoadoutModifierState(
    modifierOverrides: modifiers.modifierOverrides,
    combatEffectStacks: combat.activeStacks,
    shieldTechChoice: combat.shieldTechChoice);

  Map<String, dynamic> toJson() => {
    'modifierOverrides': modifierOverrides,
    'combatEffectStacks': combatEffectStacks,
    'shieldTechChoice': shieldTechChoice.name,
  };

  String encode() => jsonEncode(toJson());

  /// Invalid individual entries are ignored; malformed containers are rejected.
  factory LoadoutModifierState.fromJson(Map<String, dynamic> json) {
    final overrides = json['modifierOverrides'];
    final stacks = json['combatEffectStacks'];
    if ((overrides != null && overrides is! Map) ||
        (stacks != null && stacks is! Map)) {
      throw const FormatException('Invalid modifier state containers');
    }
    final choice = ShieldTechChoice.values.firstWhere(
      (e) => e.name == json['shieldTechChoice'],
      orElse: () => ShieldTechChoice.none);
    return LoadoutModifierState(
      modifierOverrides: {if (overrides is Map)
        for (final entry in overrides.entries)
          if (entry.key is String && entry.value is bool)
            entry.key as String: entry.value as bool},
      combatEffectStacks: {if (stacks is Map)
        for (final entry in stacks.entries)
          if (entry.key is String && entry.value is int && (entry.value as int) > 0)
            entry.key as String: entry.value as int},
      shieldTechChoice: choice);
  }

  /// Missing legacy data is normal. Corrupt or unsupported data returns defaults
  /// and a warning for the repository/UI to surface in the next stage.
  static ({LoadoutModifierState state, String? warning}) decode(
      String? payload, {int? version}) {
    if (payload == null && version == null) {
      return (state: LoadoutModifierState(), warning: null);
    }
    try {
      if (version != formatVersion || payload == null) {
        throw const FormatException('Unsupported or missing modifier format');
      }
      final json = jsonDecode(payload);
      if (json is! Map<String, dynamic>) {
        throw const FormatException('Expected modifier object');
      }
      return (state: LoadoutModifierState.fromJson(json), warning: null);
    } on FormatException catch (error) {
      return (state: LoadoutModifierState(), warning: error.message);
    }
  }

  /// Caller supplies the loaded build's class/spec, not the previous UI state.
  /// Catalog order is authoritative: the last eligible exclusive choice wins.
  void restore(StatModifierContext modifiers, CombatEffectContext combat,
      {required String? combatStyle, required String? discipline}) {
    modifiers.selectDiscipline(discipline);
    combat.select(combatStyle, discipline);
    modifiers.restoreOverrides(modifierOverrides);
    combat.reset();
    if (combat.isShieldTech) combat.selectShieldTechChoice(shieldTechChoice);
    for (final effect in combat.catalog) {
      final count = combatEffectStacks[effect.id] ?? 0;
      if (count <= 0 || !combat.isEligible(effect)) continue;
      combat.setStacks(effect.id, count > effect.maxStacks ? effect.maxStacks : count);
    }
  }
}
