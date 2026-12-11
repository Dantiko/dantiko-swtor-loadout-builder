import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/relic_bonuses.dart';
import 'package:dantiko_lb/models/selected_spec_context.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/services/asset_repository.dart';
import 'package:dantiko_lb/services/calculator.dart';

void main() {
  final repo = AssetRepository(gear: {}, augments: {}, crystals: {}, stims: {},
      relicBonuses: RelicBonusConfig.fromJson({}));
  CalcResult calc(StatModifierContext? state, {bool tank = false}) => computeTotals(
      repo: repo, slots: [],
      globals: const GlobalSelection(stimKey: '', crystalMainKey: '', crystalOffKey: ''),
      specContext: SelectedSpecContext(combatStyle: tank ? 'Assassin / Shadow' : null,
          discipline: tank ? 'Darkness / Kinetic Combat' : null),
      modifierContext: state);

  test('companion defaults preserve previous base bonuses and health rounding', () {
    final result = calc(StatModifierContext());
    expect(result.derived.accuracyPct, 101.0);
    expect(result.derived.critMultiplierPct, 51.0);
    expect(result.derived.maxHealth, (1.01 * (309295 + (result.raw.endurance * 14).round())).round());
    expect(result.derived.critChancePct, calc(null).derived.critChancePct);
  });
  test('each companion toggle applies independently', () {
    final state = StatModifierContext();
    final baseline = calc(state).derived;
    state.setEnabled('companion.multiplier', false);
    expect(calc(state).derived.critMultiplierPct, baseline.critMultiplierPct - 1);
    state.setEnabled('companion.critical', false);
    expect(calc(state).derived.critChancePct, closeTo(baseline.critChancePct - 1, 1e-9));
    state.setEnabled('companion.accuracy', false);
    expect(calc(state).derived.accuracyPct, 100.0);
    expect(calc(state, tank: true).derived.accuracyPct, 110.0);
    state.setEnabled('companion.health', false);
    final result = calc(state);
    expect(result.derived.maxHealth, 309295 + (result.raw.endurance * 14).round());
    state.setEnabled('class.critical', false);
    expect(calc(state).derived.critChancePct, closeTo(baseline.critChancePct - 6, 1e-9));
    state.resetAll();
    expect(calc(state).derived.critChancePct, baseline.critChancePct);
    expect(calc(state).derived.maxHealth, baseline.maxHealth);
  });
  test('healing received is informational only', () {
    final state = StatModifierContext();
    final before = calc(state);
    state.setEnabled('companion.healing', false);
    final after = calc(state);
    expect(after.totals.asMap(), before.totals.asMap());
    expect(after.derived.maxHealth, before.derived.maxHealth);
    expect(after.derived.critChancePct, before.derived.critChancePct);
    expect(after.derived.critMultiplierPct, before.derived.critMultiplierPct);
    expect(after.derived.accuracyPct, before.derived.accuracyPct);
    expect(after.derived.alacrityPct, before.derived.alacrityPct);
    expect(after.derived.defenseChancePct, before.derived.defenseChancePct);
  });
}
