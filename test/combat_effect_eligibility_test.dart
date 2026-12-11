import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/combat_effect.dart';

void main() {
  final effects = CombatEffect.parse(jsonDecode(File('assets/data/combat_effects.json').readAsStringSync()) as List<dynamic>);
  String id(String effectId) => effects.singleWhere(
    (e) => e.id == effectId,
    orElse: () => throw StateError('Missing combat effect: $effectId'),
  ).id;
  late CombatEffectContext state;
  setUp(() => state = CombatEffectContext(effects));
  test('every catalog effect matches its intended scope', () {
    for (final e in effects) {
      state.select(null, null);
      expect(state.matchesSelection(e), e.isRaidBuff);
      if (!e.isRaidBuff) {
        state.select(e.combatStyle, e.isClassEffect ? null : e.eligibleDiscipline);
        expect(state.matchesSelection(e), true, reason: e.id);
        state.select('Other', e.eligibleDiscipline);
        expect(state.matchesSelection(e), false);
      }
    }
  });
  test('raid buffs survive selection changes; other effects reset', () {
    final raid = id('combat.all.all.unlimited_power');
    final focal = id('combat.sorcerer.lightning.focal_lightning');
    state.setStacks(raid, 1);
    expect(() => state.setStacks(focal, 1), throwsStateError);
    state.select('Sorcerer / Sage', 'Lightning / Telekinetics');
    state.setStacks(focal, 5);
    state.select('Sorcerer / Sage', 'Lightning / Telekinetics');
    expect(state.stacksFor(focal), 5);
    state.select('Sorcerer / Sage', 'Madness / Balance');
    expect(state.stacksFor(focal), 0);
    state.select(null, null);
    expect(state.activeStacks, {raid: 1});
    state.reset();
    expect(state.activeStacks, isEmpty);
  });
  test('shield tech choices enforce eligibility and preserve shared Heat Blast', () {
    final heat = id('combat.powertech.shield_tech.heat_blast'), payday = id('combat.powertech.shield_tech.skill_tree_choice_payday'), contract = id('combat.powertech.shield_tech.skill_tree_choice_contracted_defense'), release = id('combat.powertech.shield_tech.skill_tree_choice_heat_release');
    expect(() => state.selectShieldTechChoice(ShieldTechChoice.payday), throwsStateError);
    state.select('Powertech / Vanguard', 'Shield Tech / Shield Specialist');
    for (final x in [heat, payday, contract, release]) {
      expect(() => state.setStacks(x, 1), throwsStateError);
    }
    state.selectShieldTechChoice(ShieldTechChoice.contractedDefense);
    state.setStacks(heat, 1);
    state.setStacks(contract, 5);
    expect(() => state.setStacks(payday, 1), throwsStateError);
    state.selectShieldTechChoice(ShieldTechChoice.heatRelease);
    expect(state.activeStacks, {heat: 1});
    state.setStacks(release, 4);
    state.selectShieldTechChoice(ShieldTechChoice.payday);
    expect(state.activeStacks, isEmpty);
    state.setStacks(payday, 1);
    expect(() => state.setStacks(heat, 1), throwsStateError);
    state.selectShieldTechChoice(ShieldTechChoice.none);
    expect(state.activeStacks, isEmpty);
  });
  test('operative exclusivity in both directions and invalid updates are atomic', () {
    final overdrive = id('combat.operative.all.skill_tree_choice_tactical_overdrive');
    for (final pair in [('Concealment / Scrapper', 'combat.operative.concealment.skill_tree_choice_tactical_critical'), ('Lethality / Ruffian', 'combat.operative.lethality.skill_tree_choice_tactical_offense')]) {
      state.select('Operative / Scoundrel', pair.$1);
      final other = id(pair.$2);
      state.setStacks(overdrive, 1);
      expect(() => state.setStacks(other, 999), throwsRangeError);
      expect(state.stacksFor(overdrive), 1);
      state.setStacks(other, 1);
      expect(state.activeStacks, {other: 1});
      state.setStacks(overdrive, 1);
      expect(state.activeStacks, {overdrive: 1});
    }
    state.select('Operative / Scoundrel', 'Medicine / Sawbones');
    state.setStacks(overdrive, 1);
    expect(() => state.setStacks(id('combat.operative.concealment.skill_tree_choice_tactical_critical'), 1), throwsStateError);
  });
  test('sniper exclusivity in both directions', () {
    final acquired = id('combat.sniper.all.skill_tree_choice_target_acquired'), beam = id('combat.sniper.engineering.skill_tree_choice_targeting_beam');
    state.select('Sniper / Gunslinger', 'Engineering / Saboteur');
    state.setStacks(acquired, 1);
    state.setStacks(beam, 1);
    expect(state.activeStacks, {beam: 1});
    state.setStacks(acquired, 1);
    expect(state.activeStacks, {acquired: 1});
    state.select('Sniper / Gunslinger', 'Virulence / Dirty Fighting');
    state.setStacks(acquired, 1);
    expect(() => state.setStacks(beam, 1), throwsStateError);
  });
}
