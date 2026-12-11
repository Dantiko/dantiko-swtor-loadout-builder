import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/datacron.dart';
import 'package:dantiko_lb/models/relic_bonuses.dart';
import 'package:dantiko_lb/models/selected_spec_context.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/services/asset_repository.dart';
import 'package:dantiko_lb/services/calculator.dart';

void main() {
  final catalog = Datacron.parse(jsonDecode(File('assets/data/datacrons.json').readAsStringSync()) as List<dynamic>);
  final repo = AssetRepository(gear: {}, augments: {}, crystals: {}, stims: {},
      relicBonuses: RelicBonusConfig.fromJson({}), datacrons: catalog);
  CalcResult calc(StatModifierContext state, {bool tank = false}) => computeTotals(
      repo: repo, slots: [],
      globals: const GlobalSelection(stimKey: '', crystalMainKey: '', crystalOffKey: ''),
      specContext: SelectedSpecContext(combatStyle: tank ? 'Assassin / Shadow' : null,
          discipline: tank ? 'Darkness / Kinetic Combat' : null), modifierContext: state);

  test('every individual Datacron changes only its declared primary ratings', () {
    final state = StatModifierContext(datacrons: catalog);
    state.setEnabled('class.mastery', false);
    state.setEnabled('class.endurance', false);
    final baseline = calc(state);
    for (final d in catalog) {
      state.setEnabled(d.id, false);
      final actual = calc(state);
      final expected = baseline.totals.asMap();
      expected['mastery'] = 1374 - d.mastery;
      expected['endurance'] = 1115 - d.endurance;
      expect(actual.totals.asMap(), expected, reason: d.id);
      state.setEnabled(d.id, true);
      expect(calc(state).totals.asMap(), baseline.totals.asMap(), reason: d.id);
    }
  });

  test('mixed faction selection stacks with class, companion and guild bonuses', () {
    final state = StatModifierContext(datacrons: catalog);
    for (final d in catalog) {
      state.setEnabled(d.id, d.location.startsWith('Balmorra') || d.location == 'Fleet');
    }
    // Imperial +8 mastery, Republic +12 mastery/+3 endurance, Fleet +10/+10.
    for (final tank in [false, true]) {
      for (final classBuff in [false, true]) {
        for (final companion in [false, true]) {
          state.setEnabled('class.mastery', classBuff);
          state.setEnabled('class.endurance', classBuff);
          state.setEnabled('class.critical', classBuff);
          state.setEnabled('companion.health', companion);
          state.setEnabled('companion.critical', companion);
          for (final guild in ['', 'guild.critical', 'guild.alacrity']) {
            state.setEnabled('guild.critical', false);
            state.setEnabled('guild.alacrity', false);
            if (guild.isNotEmpty) state.setEnabled(guild, true);
            final result = calc(state, tank: tank);
            final m = 1180 * (classBuff ? 1.05 : 1.0);
            final e = 1048 * (tank ? (classBuff ? 1.10 : 1.05) : (classBuff ? 1.05 : 1.0));
            expect(result.raw.mastery, closeTo(m, 1e-9));
            expect(result.raw.endurance, closeTo(e, 1e-9));
            expect(result.totals.mastery, m.round());
            expect(result.totals.endurance, e.round());
            expect(result.derived.maxHealth, ((309295 + (e * 14).round()) * (companion ? 1.01 : 1.0)).round());
            final crit = 20 * (1 - pow(0.95, (m / 85) / 12.93)) + 5 +
                (classBuff ? 5 : 0) + (companion ? 1 : 0) + (guild == 'guild.critical' ? 5 : 0);
            expect(result.derived.critChancePct, closeTo(crit, 1e-9));
            expect(result.derived.alacrityPct, guild == 'guild.alacrity' ? 5.0 : 0.0);
          }
        }
      }
    }
    state.selectDiscipline('Darkness / Kinetic Combat');
    expect(catalog.where((d) => state.isEnabled(d.id)).length, 9);
    state.resetAll();
    expect(catalog.every((d) => state.isEnabled(d.id)), isTrue);
    expect(state.isEnabled('guild.critical'), isFalse);
    expect(state.isEnabled('guild.alacrity'), isFalse);
  });
}
