import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/combat_effect.dart';
import 'package:dantiko_lb/models/relic_effect.dart';
import 'package:dantiko_lb/models/selected_spec_context.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/services/asset_repository.dart';
import 'package:dantiko_lb/services/calculator.dart';
import 'package:dantiko_lb/services/enums.dart';
import 'package:dantiko_lb/services/key_builders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AssetRepository repo;
  setUpAll(() async { repo = await AssetRepository.load(); });
  test('equipped Darkness: raid buffs, stacks, datacrons and relics combine', () {
    const style = 'Assassin / Shadow';
    const spec = 'Darkness / Kinetic Combat';
    final modifiers = StatModifierContext(datacrons: repo.datacrons!);
    final combat = CombatEffectContext(repo.combatEffects)..select(style, spec);
    CalcResult calc({bool active = true, bool shield = true}) => computeTotals(
      repo: repo, specContext: const SelectedSpecContext(combatStyle: style, discipline: spec),
      modifierContext: modifiers, combatEffectContext: combat,
      slots: [
        const SlotSelection(slot: GearSlot.HEAD, rating: 344, focus: StatFocus.SHIELD, augmentKey: 'AUG_318_MASTERY', preferredProfile: PreferredProfile.TANK),
        if (shield) const SlotSelection(slot: GearSlot.OFF_HAND, rating: 344, focus: StatFocus.ABSORB, augmentKey: '', preferredProfile: PreferredProfile.TANK),
        SlotSelection(slot: GearSlot.RELIC_1, rating: 344, focus: StatFocus.NONE, augmentKey: '', preferredProfile: PreferredProfile.DPS, relicEffect: RelicEffectType.masteryProc, relicActive: active),
        const SlotSelection(slot: GearSlot.RELIC_2, rating: 344, focus: StatFocus.SHIELD, augmentKey: '', preferredProfile: PreferredProfile.TANK, relicEffect: RelicEffectType.shieldPassive),
      ], globals: const GlobalSelection(stimKey: 'STIM_MASTERY', crystalMainKey: 'CRYSTAL_MASTERY', crystalOffKey: 'CRYSTAL_CRITICAL'));
    final base = calc();
    expect(base.warnings, isEmpty);
    final inactive = calc(active: false);
    final proc = repo.relicBonuses.proc[344]!;
    expect(base.raw.mastery - inactive.raw.mastery, closeTo(proc * 1.05, 1e-8));
    combat.setStacks('combat.all.all.unlimited_power', 1);
    combat.setStacks('combat.all.all.supercharged_celerity', 1);
    combat.setStacks('combat.all.all.tactical_superiority', 1);
    combat.setStacks('combat.assassin.darkness.dark_ward', 1);
    combat.setStacks('combat.assassin.darkness.dark_bulwark', 10);
    combat.setStacks('combat.assassin.darkness.redirected_wrath', 8);
    combat.setStacks('combat.assassin.darkness.recklessness', 1);
    modifiers.setEnabled('guild.critical', true);
    final boosted = calc();
    expect(boosted.warnings, isEmpty);
    expect(boosted.raw.mastery, closeTo(base.raw.mastery / 1.05 * 1.15, 1e-8));
    expect(boosted.raw.endurance, closeTo(base.raw.endurance / 1.10 * 1.20, 1e-8));
    expect(boosted.derived.alacrityPct, closeTo(base.derived.alacrityPct + 10, 1e-8));
    expect(boosted.derived.shieldChancePct!, closeTo(base.derived.shieldChancePct! + 18, 1e-8));
    expect(boosted.derived.absorbPct!, closeTo(base.derived.absorbPct! + 56, 1e-8));
    double masteryCrit(double m) => drCurvePercent(rating: m, level: 85, divisor: 12.93, capMultiplier: 20);
    expect(boosted.derived.critChancePct, closeTo(base.derived.critChancePct + 75 + masteryCrit(boosted.raw.mastery) - masteryCrit(base.raw.mastery), 1e-8));
    expect(boosted.derived.maxHealth, ((309295 + (boosted.raw.endurance * 14).round()) * 1.01).round());
    for (final key in ['power','defense','critical','alacrity','accuracy','shield','absorb']) {
      expect(boosted.totals.asMap()[key], base.totals.asMap()[key], reason: key);
    }
    expect(boosted.raw.mastery - calc(active: false).raw.mastery, closeTo(proc * 1.15, 1e-8));
    expect(calc(shield: false).derived.shieldChancePct, isNull);
    expect(calc(shield: false).derived.absorbPct, isNull);
    for (final d in repo.datacrons!) { modifiers.setEnabled(d.id, false); }
    final noDatacrons = calc();
    expect(boosted.raw.mastery - noDatacrons.raw.mastery, closeTo(224 * 1.15, 1e-8));
    expect(boosted.raw.endurance - noDatacrons.raw.endurance, closeTo(80 * 1.20, 1e-8));
    modifiers.setEnabled('guild.alacrity', true);
    expect(calc().derived.alacrityPct, closeTo(noDatacrons.derived.alacrityPct + 5, 1e-8));
    combat.reset();
    modifiers.resetAll();
    final restored = calc();
    expect(restored.totals.asMap(), base.totals.asMap());
    expect(restored.derived.critChancePct, base.derived.critChancePct);
    expect(restored.derived.absorbPct, base.derived.absorbPct);
    expect(restored.derived.maxHealth, base.derived.maxHealth);
  });
}
