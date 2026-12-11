import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/relic_bonuses.dart';
import 'package:dantiko_lb/models/selected_spec_context.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/services/asset_repository.dart';
import 'package:dantiko_lb/services/calculator.dart';

void main() {
  final repo = AssetRepository(gear: {}, augments: {}, crystals: {}, stims: {},
      relicBonuses: RelicBonusConfig.fromJson({}));
  CalcResult calc(StatModifierContext state, String? style, String? spec) => computeTotals(
      repo: repo, slots: [],
      globals: const GlobalSelection(stimKey: '', crystalMainKey: '', crystalOffKey: ''),
      specContext: SelectedSpecContext(combatStyle: style, discipline: spec),
      modifierContext: state);
  test('endurance passives stack additively and feed health', () {
    final state = StatModifierContext();
    for (final buff in [true, false]) {
      state.setEnabled('class.endurance', buff);
      for (final spec in ['Darkness / Kinetic Combat', 'Deception / Infiltration', 'Hatred / Serenity']) {
        final result = calc(state, 'Assassin / Shadow', spec);
        final multiplier = spec.startsWith('Darkness') ? (buff ? 1.10 : 1.05) : (buff ? 1.08 : 1.03);
        final e = 1115 * multiplier;
        expect(result.raw.endurance, closeTo(e, 1e-9));
        expect(result.totals.endurance, e.round());
        expect(result.derived.maxHealth, (1.01 * (309295 + (e * 14).round())).round());
      }
      expect(calc(state, null, null).raw.endurance, closeTo(1115 * (buff ? 1.05 : 1.0), 1e-9));
    }
  });
  test('critical passives stack independently and do not change ratings', () {
    final state = StatModifierContext();
    for (final classBuff in [true, false]) {
      for (final companion in [true, false]) {
        for (final fortune in [true, false]) {
          state.setEnabled('class.critical', classBuff);
          state.setEnabled('companion.critical', companion);
          state.setEnabled('guild.critical', fortune);
          final base = calc(state, null, null);
          final ap = calc(state, 'Powertech / Vanguard', 'Advanced Prototype / Tactics');
          final bg = calc(state, 'Mercenary / Commando', 'Bodyguard / Combat Medic');
          expect(ap.derived.critChancePct, closeTo(base.derived.critChancePct + 2, 1e-9));
          expect(bg.derived.critChancePct, closeTo(base.derived.critChancePct + 3, 1e-9));
          for (final result in [ap, bg]) {
            expect(result.totals.asMap(), base.totals.asMap());
            expect(result.derived.critMultiplierPct, base.derived.critMultiplierPct);
          }
          expect(ap.derived.defenseChancePct, closeTo(base.derived.defenseChancePct + 3, 1e-9));
          expect(calc(state, 'Powertech / Vanguard', 'Pyrotech / Plasmatech').derived.critChancePct, base.derived.critChancePct);
        }
      }
    }
  });
}
