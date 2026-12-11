/// Stable identifiers must not change when display labels change.
enum ModifierCategory { classBuffs, companionBonuses, datacrons, guildBuffs, combatEffects }

class StatModifier {
  final String id;
  final ModifierCategory category;
  final String label;
  final bool defaultEnabled;
  final String? discipline;

  const StatModifier({required this.id, required this.category,
    required this.label, this.defaultEnabled = false, this.discipline});
}

/// Definitions will be activated as their calculation phases are implemented.
const globalModifierDefinitions = <StatModifier>[
  StatModifier(id: 'class.endurance', category: ModifierCategory.classBuffs, label: '+5% Endurance', defaultEnabled: true),
  StatModifier(id: 'class.mastery', category: ModifierCategory.classBuffs, label: '+5% Mastery', defaultEnabled: true),
  StatModifier(id: 'class.critical', category: ModifierCategory.classBuffs, label: '+5% Critical Chance', defaultEnabled: true),
  StatModifier(id: 'class.damage', category: ModifierCategory.classBuffs, label: '+5% Bonus Damage', defaultEnabled: true),
  StatModifier(id: 'companion.accuracy', category: ModifierCategory.companionBonuses, label: '+1% Accuracy', defaultEnabled: true),
  StatModifier(id: 'companion.multiplier', category: ModifierCategory.companionBonuses, label: '+1% Critical Multiplier', defaultEnabled: true),
  StatModifier(id: 'companion.health', category: ModifierCategory.companionBonuses, label: '+1% Maximum Health', defaultEnabled: true),
  StatModifier(id: 'companion.healing', category: ModifierCategory.companionBonuses, label: '+1% Healing Received', defaultEnabled: true),
  StatModifier(id: 'companion.critical', category: ModifierCategory.companionBonuses, label: '+1% Critical Chance', defaultEnabled: true),
  StatModifier(id: 'guild.critical', category: ModifierCategory.guildBuffs, label: '+5% Critical Chance'),
  StatModifier(id: 'guild.alacrity', category: ModifierCategory.guildBuffs, label: '+5% Alacrity'),
];
