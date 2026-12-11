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

  test('guild bonuses default off, are exclusive and apply direct percentages', () {
    final state = StatModifierContext();
    final baseline = calc(state);
    expect(baseline.derived.critChancePct, calc(null).derived.critChancePct);
    expect(baseline.derived.alacrityPct, calc(null).derived.alacrityPct);
    state.setEnabled('guild.critical', true);
    expect(calc(state).derived.critChancePct, closeTo(baseline.derived.critChancePct + 5, 1e-9));
    expect(calc(state).derived.alacrityPct, baseline.derived.alacrityPct);
    state.setEnabled('guild.alacrity', true);
    expect(state.isEnabled('guild.critical'), false);
    expect(calc(state).derived.critChancePct, baseline.derived.critChancePct);
    expect(calc(state).derived.alacrityPct, closeTo(baseline.derived.alacrityPct + 5, 1e-9));
    expect(calc(state).totals.asMap(), baseline.totals.asMap());
    state.selectDiscipline('Darkness / Kinetic Combat');
    expect(state.isEnabled('guild.alacrity'), true);
    state.setEnabled('guild.alacrity', false);
    expect(calc(state).derived.alacrityPct, baseline.derived.alacrityPct);
    state.setEnabled('guild.critical', true);
    state.resetAll();
    expect(calc(state).derived.critChancePct, baseline.derived.critChancePct);
    expect(state.isEnabled('guild.critical'), false);
    expect(state.isEnabled('guild.alacrity'), false);
  });
  test('guild critical stacks independently with class and companion bonuses', () {
    final state = StatModifierContext();
    state.setEnabled('class.critical', false);
    state.setEnabled('companion.critical', false);
    final baseline = calc(state).derived.critChancePct;
    state.setEnabled('guild.critical', true);
    expect(calc(state).derived.critChancePct, closeTo(baseline + 5, 1e-9));
    state.setEnabled('class.critical', true);
    state.setEnabled('companion.critical', true);
    expect(calc(state).derived.critChancePct, closeTo(baseline + 11, 1e-9));
  });
}
