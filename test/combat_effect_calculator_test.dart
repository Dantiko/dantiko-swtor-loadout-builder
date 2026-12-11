import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/combat_effect.dart';
import 'package:dantiko_lb/models/relic_bonuses.dart';
import 'package:dantiko_lb/models/selected_spec_context.dart';
import 'package:dantiko_lb/services/asset_repository.dart';
import 'package:dantiko_lb/services/calculator.dart';
import 'package:dantiko_lb/services/enums.dart';
import 'package:dantiko_lb/services/key_builders.dart';

void main() {
  final effects = CombatEffect.parse(jsonDecode(File('assets/data/combat_effects.json').readAsStringSync()) as List<dynamic>);
  final repo = AssetRepository(gear: {}, augments: {}, crystals: {}, stims: {},
      relicBonuses: RelicBonusConfig.fromJson({}), combatEffects: effects);
  CalcResult calc(CombatEffectContext state, {String? style, String? spec, bool shield = true}) => computeTotals(
      repo: repo, slots: shield ? [const SlotSelection(slot: GearSlot.OFF_HAND,
          rating: 344, focus: StatFocus.ABSORB, augmentKey: '', preferredProfile: PreferredProfile.TANK)] : [],
      globals: const GlobalSelection(stimKey: '', crystalMainKey: '', crystalOffKey: ''),
      specContext: SelectedSpecContext(combatStyle: style ?? state.combatStyle, discipline: spec ?? state.discipline),
      combatEffectContext: state);
  test('every catalog effect applies its declared contributions at every stack count', () {
    for (final effect in effects) {
      final state = CombatEffectContext(effects);
      if (!effect.isRaidBuff) state.select(effect.combatStyle, effect.isClassEffect ? null : effect.eligibleDiscipline);
      if (state.isShieldTech) {
        state.selectShieldTechChoice(effect.id.endsWith('payday') ? ShieldTechChoice.payday :
            effect.id.endsWith('heat_release') ? ShieldTechChoice.heatRelease : ShieldTechChoice.contractedDefense);
      }
      final base = calc(state);
      for (var n = 1; n <= effect.maxStacks; n++) {
        state.setStacks(effect.id, n);
        final actual = calc(state);
        double b(CombatStat stat) => (effect.bonuses[stat] ?? 0.0) * n;
        final m = base.raw.mastery + 1374 * b(CombatStat.mastery) / 100;
        final e = base.raw.endurance + 1115 * b(CombatStat.endurance) / 100;
        void near(double actual, double expected) => expect(actual, closeTo(expected, 1e-8), reason: '${effect.id} stacks $n');
        near(actual.raw.mastery, m);
        near(actual.raw.endurance, e);
        expect(actual.totals.mastery, actual.raw.mastery.round());
        expect(actual.totals.endurance, actual.raw.endurance.round());
        expect(actual.derived.maxHealth, ((1.01 + b(CombatStat.maxHealth)/100) * (309295 + (actual.raw.endurance * 14).round())).round());
        near(actual.derived.critChancePct, base.derived.critChancePct + b(CombatStat.criticalChance) +
            drCurvePercent(rating: m, level: 85, divisor: 12.93, capMultiplier: 20) -
            drCurvePercent(rating: base.raw.mastery, level: 85, divisor: 12.93, capMultiplier: 20));
        near(actual.derived.critMultiplierPct, base.derived.critMultiplierPct + b(CombatStat.criticalMultiplier));
        near(actual.derived.alacrityPct, base.derived.alacrityPct + b(CombatStat.alacrity));
        near(actual.derived.accuracyPct, base.derived.accuracyPct + b(CombatStat.accuracy));
        near(actual.derived.defenseChancePct, base.derived.defenseChancePct + b(CombatStat.defense));
        near(actual.derived.shieldChancePct!, base.derived.shieldChancePct! + b(CombatStat.shield));
        near(actual.derived.absorbPct!, base.derived.absorbPct! + b(CombatStat.absorb));
      }
      state.setStacks(effect.id, 0);
      expect(calc(state).totals.asMap(), base.totals.asMap());
    }
  });
  test('raid primaries stack with Darkness passives; stale discipline effects do not apply', () {
    final state = CombatEffectContext(effects)..select('Assassin / Shadow', 'Darkness / Kinetic Combat');
    state.setStacks('combat.all.all.unlimited_power', 1);
    state.setStacks('combat.assassin.darkness.dark_ward', 1);
    expect(calc(state).raw.endurance, closeTo(1115 * 1.20, 1e-9));
    expect(calc(state).raw.mastery, closeTo(1374 * 1.15, 1e-9));
    expect(calc(state, shield: false).derived.shieldChancePct, isNull);
    expect(calc(state, shield: false).derived.absorbPct, isNull);
    final stale = calc(state, style: 'Sorcerer / Sage', spec: 'Lightning / Telekinetics');
    expect(stale.derived.shieldChancePct, 5.0);
    expect(stale.raw.mastery, closeTo(1374 * 1.15, 1e-9));
  });
  test('Focal Lightning starts off and adds one point per stack', () {
    final state = CombatEffectContext(effects)..select('Sorcerer / Sage', 'Lightning / Telekinetics');
    expect(calc(state).derived.alacrityPct, 0.0);
    for (var n = 1; n <= 5; n++) {
      state.setStacks('combat.sorcerer.lightning.focal_lightning', n);
      expect(calc(state).derived.alacrityPct, n.toDouble());
    }
    state.setStacks('combat.all.all.supercharged_celerity', 1);
    expect(calc(state).derived.alacrityPct, 15.0);
  });
  test('Supercharged Velocity adds 1.5 points of alacrity and critical damage per stack', () {
    const id = 'combat.mercenary.arsenal.supercharged_velocity';
    final state = CombatEffectContext(effects)..select('Mercenary / Commando', 'Arsenal / Gunnery');
    final base = calc(state).derived;
    expect(base.alacrityPct, closeTo(3.0, 1e-8));
    for (var n = 0; n <= 6; n++) {
      state.setStacks(id, n);
      final actual = calc(state).derived;
      expect(actual.alacrityPct, closeTo(base.alacrityPct + 1.5 * n, 1e-8));
      expect(actual.critMultiplierPct, closeTo(base.critMultiplierPct + 1.5 * n, 1e-8));
      expect(actual.critChancePct, closeTo(base.critChancePct, 1e-8));
    }
    state.setStacks(id, 0);
    expect(calc(state).derived.alacrityPct, closeTo(base.alacrityPct, 1e-8));
    expect(calc(state).derived.critMultiplierPct, closeTo(base.critMultiplierPct, 1e-8));
  });

}
