enum CombatStat {
  mastery, endurance, maxHealth, criticalChance, criticalMultiplier,
  alacrity, accuracy, defense, shield, absorb;

  bool get isMultiplier => this == mastery || this == endurance || this == maxHealth;
}

class CombatEffect {
  final String id, combatStyle, discipline, effectName, sourceBonus, tooltip;
  final int maxStacks;
  final Map<CombatStat, double> bonuses;

  CombatEffect._({required this.id, required this.combatStyle,
    required this.discipline, required this.effectName, required this.sourceBonus,
    required this.tooltip, required this.maxStacks, required this.bonuses});

  bool get isRaidBuff => combatStyle == 'All';
  String get eligibleDiscipline => discipline.replaceFirst(
      RegExp(r' \((Skill Tree Choice|Implant Choice)\)$'), '');
  bool get isClassEffect => !isRaidBuff && eligibleDiscipline == 'All';

  factory CombatEffect.fromJson(Map<String, dynamic> json) {
    final bonuses = (json['bonuses'] as Map<String, dynamic>).map(
      (key, value) => MapEntry(CombatStat.values.byName(key), (value as num).toDouble()));
    final effect = CombatEffect._(
      id: json['id'] as String, combatStyle: json['combatStyle'] as String,
      discipline: json['discipline'] as String, effectName: json['effectName'] as String,
      sourceBonus: json['sourceBonus'] as String, tooltip: json['tooltip'] as String,
      maxStacks: json['maxStacks'] as int, bonuses: Map.unmodifiable(bonuses));
    if (!effect.id.startsWith('combat.') || effect.maxStacks < 1 ||
        [effect.combatStyle, effect.discipline, effect.effectName, effect.tooltip,
          effect.sourceBonus].any((s) => s.trim().isEmpty) ||
        (effect.isRaidBuff && effect.discipline != 'All') || bonuses.isEmpty ||
        bonuses.values.any((v) => !v.isFinite || v <= 0)) {
      throw FormatException('Invalid combat effect: ${effect.id}');
    }
    return effect;
  }

  static List<CombatEffect> parse(List<dynamic> json) {
    final ids = <String>{};
    final effects = json.map((e) => CombatEffect.fromJson(e as Map<String, dynamic>)).toList();
    for (final effect in effects) {
      if (!ids.add(effect.id)) throw FormatException('Duplicate combat effect: ${effect.id}');
    }
    return List.unmodifiable(effects);
  }
}

// Low-level stack storage. Use CombatEffectContext for eligible selections.
class CombatEffectStacks {
  final Map<String, CombatEffect> _catalog;
  final Map<String, int> _active = {};
  CombatEffectStacks(Iterable<CombatEffect> catalog)
      : _catalog = {for (final effect in catalog) effect.id: effect};

  int stacksFor(String id) => _active[id] ?? 0;
  Map<String, int> get activeStacks => Map.unmodifiable(_active);

  void setStacks(String id, int stacks) {
    final effect = _catalog[id];
    if (effect == null) throw ArgumentError.value(id, 'id', 'Unknown combat effect');
    if (stacks < 0 || stacks > effect.maxStacks) {
      throw RangeError.range(stacks, 0, effect.maxStacks, 'stacks');
    }
    if (stacks == 0) { _active.remove(id); } else { _active[id] = stacks; }
  }

  void reset() => _active.clear();
}

/// Skill tree eligibility is separate from active stack counts.
enum ShieldTechChoice { none, payday, contractedDefense, heatRelease }

class CombatEffectContext {
  final List<CombatEffect> catalog;
  final CombatEffectStacks _stacks;
  String? _style, _discipline;
  ShieldTechChoice _choice = ShieldTechChoice.none;
  CombatEffectContext(Iterable<CombatEffect> effects)
      : this._(List.unmodifiable(effects));
  CombatEffectContext._(this.catalog) : _stacks = CombatEffectStacks(catalog);

  static const _shieldStyle = 'Powertech / Vanguard';
  static const _shieldSpec = 'Shield Tech / Shield Specialist';
  static const _heat = 'combat.powertech.shield_tech.heat_blast';
  static const _payday = 'combat.powertech.shield_tech.skill_tree_choice_payday';
  static const _contract = 'combat.powertech.shield_tech.skill_tree_choice_contracted_defense';
  static const _release = 'combat.powertech.shield_tech.skill_tree_choice_heat_release';
  static const _exclusive = [
    ['combat.operative.all.skill_tree_choice_tactical_overdrive',
     'combat.operative.concealment.skill_tree_choice_tactical_critical',
     'combat.operative.lethality.skill_tree_choice_tactical_offense'],
    ['combat.sniper.all.skill_tree_choice_target_acquired',
     'combat.sniper.engineering.skill_tree_choice_targeting_beam'],
  ];
  String? get combatStyle => _style;
  String? get discipline => _discipline;
  ShieldTechChoice get shieldTechChoice => _choice;
  bool get isShieldTech => _style == _shieldStyle && _discipline == _shieldSpec;
  Map<String, int> get activeStacks => _stacks.activeStacks;
  int stacksFor(String id) => _stacks.stacksFor(id);

  bool matchesSelection(CombatEffect effect) => effect.isRaidBuff ||
      (effect.combatStyle == _style &&
       (effect.isClassEffect || effect.eligibleDiscipline == _discipline));

  bool isEligible(CombatEffect effect) {
    if (!matchesSelection(effect)) return false;
    switch (effect.id) {
      case _heat: return _choice == ShieldTechChoice.contractedDefense || _choice == ShieldTechChoice.heatRelease;
      case _payday: return _choice == ShieldTechChoice.payday;
      case _contract: return _choice == ShieldTechChoice.contractedDefense;
      case _release: return _choice == ShieldTechChoice.heatRelease;
      default: return true;
    }
  }

  void select(String? style, String? discipline) {
    if (_style == style && _discipline == discipline) return;
    _style = style;
    _discipline = discipline;
    _choice = ShieldTechChoice.none;
    for (final effect in catalog) {
      if (!effect.isRaidBuff) _stacks.setStacks(effect.id, 0);
    }
  }

  void selectShieldTechChoice(ShieldTechChoice choice) {
    if (!isShieldTech && choice != ShieldTechChoice.none) {
      throw StateError('Shield Tech selection required');
    }
    _choice = choice;
    for (final effect in catalog) {
      if (!isEligible(effect)) _stacks.setStacks(effect.id, 0);
    }
  }

  void setStacks(String id, int stacks) {
    final effect = catalog.firstWhere((e) => e.id == id,
        orElse: () => throw ArgumentError.value(id, 'id', 'Unknown combat effect'));
    if (stacks < 0 || stacks > effect.maxStacks) {
      throw RangeError.range(stacks, 0, effect.maxStacks, 'stacks');
    }
    if (stacks > 0 && !isEligible(effect)) throw StateError('Ineligible combat effect: $id');
    if (stacks > 0) {
      for (final group in _exclusive) {
        if (group.contains(id)) {
          for (final other in catalog) {
            if (other.id != id && group.contains(other.id)) _stacks.setStacks(other.id, 0);
          }
        }
      }
    }
    _stacks.setStacks(id, stacks);
  }

  /// Clear all effects, retaining the selected character context.
  void reset() {
    _stacks.reset();
    _choice = ShieldTechChoice.none;
  }
}
