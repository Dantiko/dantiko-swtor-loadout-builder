import 'stat_modifier.dart';
import 'datacron.dart';

/// Session state. Relics remain owned by their existing gear slots.
class StatModifierContext {
  final Map<String, StatModifier> _definitions;
  final Set<String> _enabled = {};
  String? _discipline;

  StatModifierContext({Iterable<StatModifier> definitions = globalModifierDefinitions,
      Iterable<Datacron> datacrons = const []})
      : _definitions = {for (final definition in definitions) definition.id: definition,
          for (final datacron in datacrons) datacron.id: datacron.definition} {
    resetAll();
  }

  Set<String> get enabledIds => Set.unmodifiable(_enabled);
  bool hasDefinition(String id) => _definitions.containsKey(id);
  bool isEnabled(String id) => _enabled.contains(id);

  void setEnabled(String id, bool enabled) {
    final definition = _definitions[id];
    if (definition == null) return;
    if (!enabled) { _enabled.remove(id); return; }
    if (definition.category == ModifierCategory.combatEffects &&
        (_discipline == null || definition.discipline != _discipline)) {
      return;
    }
    if (definition.category == ModifierCategory.guildBuffs) {
      _enabled.removeWhere((other) => _definitions[other]?.category == ModifierCategory.guildBuffs);
    }
    _enabled.add(id);
  }

  void clearCombatEffects() => _enabled.removeWhere((id) =>
      _definitions[id]?.category == ModifierCategory.combatEffects);

  void selectDiscipline(String? discipline) {
    if (_discipline != discipline) clearCombatEffects();
    _discipline = discipline;
  }

  bool _defaultFor(StatModifier definition) => definition.defaultEnabled &&
      definition.category != ModifierCategory.combatEffects &&
      definition.category != ModifierCategory.guildBuffs;

  Map<String, bool> get modifierOverrides => Map.unmodifiable({
    for (final definition in _definitions.values)
      if (definition.category != ModifierCategory.combatEffects &&
          isEnabled(definition.id) != _defaultFor(definition))
        definition.id: isEnabled(definition.id),
  });

  /// Restore in catalog order, so exclusive guild choices are deterministic.
  void restoreOverrides(Map<String, bool> overrides) {
    resetAll();
    for (final definition in _definitions.values) {
      if (definition.category == ModifierCategory.combatEffects) continue;
      final enabled = overrides[definition.id];
      if (enabled != null) setEnabled(definition.id, enabled);
    }
  }

  void resetAll() {
    _enabled.clear();
    for (final definition in _definitions.values) {
      if (_defaultFor(definition)) {
        setEnabled(definition.id, true);
      }
    }
  }
}
