import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/combat_effect.dart';
import 'package:dantiko_lb/models/datacron.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/models/loadout_modifier_state.dart';

void main() {
  final effects = CombatEffect.parse(jsonDecode(File('assets/data/combat_effects.json').readAsStringSync()) as List<dynamic>);
  final datacrons = Datacron.parse(jsonDecode(File('assets/data/datacrons.json').readAsStringSync()) as List<dynamic>);
  const raid = 'combat.all.all.unlimited_power';
  const heat = 'combat.powertech.shield_tech.heat_blast';
  const contract = 'combat.powertech.shield_tech.skill_tree_choice_contracted_defense';
  const payday = 'combat.powertech.shield_tech.skill_tree_choice_payday';
  const style = 'Powertech / Vanguard';
  const spec = 'Shield Tech / Shield Specialist';
  late StatModifierContext modifiers;
  late CombatEffectContext combat;
  setUp(() {
    modifiers = StatModifierContext(datacrons: datacrons);
    combat = CombatEffectContext(effects);
  });
  void restore(LoadoutModifierState state, {String? s = style, String? d = spec}) =>
      state.restore(modifiers, combat, combatStyle: s, discipline: d);
  test('defaults serialize without overrides', () {
    final state = LoadoutModifierState.capture(modifiers, combat);
    expect(state.modifierOverrides, isEmpty);
    expect(state.combatEffectStacks, isEmpty);
    expect(state.shieldTechChoice, ShieldTechChoice.none);
  });
  test('round trip preserves global overrides and eligible stacks', () {
    modifiers.setEnabled('class.mastery', false);
    modifiers.setEnabled('companion.health', false);
    modifiers.setEnabled(datacrons.first.id, false);
    modifiers.setEnabled('guild.alacrity', true);
    combat.select(style, spec);
    combat.selectShieldTechChoice(ShieldTechChoice.contractedDefense);
    combat.setStacks(raid, 1);
    combat.setStacks(heat, 1);
    combat.setStacks(contract, 3);
    final snapshot = LoadoutModifierState.capture(modifiers, combat);
    final decoded = LoadoutModifierState.decode(snapshot.encode(), version: 1);
    expect(decoded.warning, isNull);
    modifiers.resetAll(); combat.reset();
    restore(decoded.state);
    expect(LoadoutModifierState.capture(modifiers, combat).toJson(), snapshot.toJson());
  });
  test('legacy load clears previous state and restores defaults', () {
    modifiers.setEnabled('class.mastery', false);
    combat.setStacks(raid, 1);
    final decoded = LoadoutModifierState.decode(null);
    expect(decoded.warning, isNull);
    restore(decoded.state);
    expect(modifiers.isEnabled('class.mastery'), true);
    expect(combat.activeStacks, isEmpty);
    expect(combat.shieldTechChoice, ShieldTechChoice.none);
  });
  test('unknown ids, invalid stacks and incompatible effects are ignored', () {
    restore(LoadoutModifierState.fromJson({
      'modifierOverrides': {'unknown': true, 'class.mastery': 'false'},
      'combatEffectStacks': {raid: 99, heat: -1, contract: 99, payday: 1, 'unknown': 2},
      'shieldTechChoice': 'contractedDefense',
    }));
    expect(modifiers.isEnabled('unknown'), false);
    expect(modifiers.isEnabled('class.mastery'), true);
    expect(combat.activeStacks, {raid: 1, contract: 5});
  });
  test('wrong discipline cannot restore shield choice or effects', () {
    restore(LoadoutModifierState(combatEffectStacks: {heat: 1, raid: 1},
      shieldTechChoice: ShieldTechChoice.contractedDefense), s: null, d: null);
    expect(combat.activeStacks, {raid: 1});
    expect(combat.shieldTechChoice, ShieldTechChoice.none);
  });
  test('guild conflict uses catalog order independent of input order', () {
    restore(LoadoutModifierState(modifierOverrides: {'guild.alacrity': true, 'guild.critical': true}));
    expect(modifiers.isEnabled('guild.alacrity'), true);
    expect(modifiers.isEnabled('guild.critical'), false);
  });
  test('combat conflicts use catalog order', () {
    const overdrive = 'combat.operative.all.skill_tree_choice_tactical_overdrive';
    const critical = 'combat.operative.concealment.skill_tree_choice_tactical_critical';
    restore(LoadoutModifierState(combatEffectStacks: {critical: 2, overdrive: 1}),
      s: 'Operative / Scoundrel', d: 'Concealment / Scrapper');
    final winner = effects.where((e) => e.id == overdrive || e.id == critical).last.id;
    expect(combat.activeStacks.keys, [winner]);
  });
  test('new datacrons inherit defaults', () {
    final state = LoadoutModifierState.capture(modifiers, combat);
    final newer = StatModifierContext(datacrons: [...datacrons, const Datacron(id: 'datacron.future', location: 'Future', name: 'Future', mastery: 1, endurance: 0)]);
    state.restore(newer, combat, combatStyle: null, discipline: null);
    expect(newer.isEnabled('datacron.future'), true);
  });
  test('corrupt or unsupported payload warns and restores defaults', () {
    for (final result in [LoadoutModifierState.decode('{', version: 1),
      LoadoutModifierState.decode('[]', version: 1),
      LoadoutModifierState.decode('{"modifierOverrides":[]}', version: 1),
      LoadoutModifierState.decode('{}', version: 99)]) {
      expect(result.warning, isNotNull);
      expect(result.state.modifierOverrides, isEmpty);
      expect(result.state.combatEffectStacks, isEmpty);
    }
  });
  test('snapshots are independent and immutable', () {
    final state = LoadoutModifierState.capture(modifiers, combat);
    modifiers.setEnabled('class.mastery', false);
    combat.setStacks(raid, 1);
    expect(state.modifierOverrides, isEmpty);
    expect(state.combatEffectStacks, isEmpty);
    expect(() => state.modifierOverrides['class.mastery'] = false, throwsUnsupportedError);
  });
}
