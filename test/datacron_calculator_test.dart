import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/datacron.dart';
import 'package:dantiko_lb/models/relic_bonuses.dart';
import 'package:dantiko_lb/models/selected_spec_context.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/services/asset_repository.dart';
import 'package:dantiko_lb/services/calculator.dart';
import 'package:dantiko_lb/services/stat_modifier_engine.dart';

void main() {
  final catalog = Datacron.parse(jsonDecode(File('assets/data/datacrons.json').readAsStringSync()) as List<dynamic>);
  final repo = AssetRepository(gear: {}, augments: {}, crystals: {}, stims: {},
      relicBonuses: RelicBonusConfig.fromJson({}), datacrons: catalog);
  final legacy = AssetRepository(gear: {}, augments: {}, crystals: {}, stims: {},
      relicBonuses: RelicBonusConfig.fromJson({}));
  CalcResult calc(StatModifierContext? state, {bool tank = false, bool old = false}) => computeTotals(
      repo: old ? legacy : repo, slots: [],
      globals: const GlobalSelection(stimKey: '', crystalMainKey: '', crystalOffKey: ''),
      specContext: SelectedSpecContext(combatStyle: tank ? 'Assassin / Shadow' : null,
          discipline: tank ? 'Darkness / Kinetic Combat' : null), modifierContext: state);
  const engine = StatModifierEngine();
  test('catalog totals and default parity', () {
    final state = StatModifierContext(datacrons: catalog);
    expect(catalog.length, 69);
    expect(catalog.map((d) => d.location).toSet().length, 27);
    expect(state.enabledIds.length, 78);
    final totals = engine.resolveDatacrons(catalog, state);
    expect(totals.mastery, 224);
    expect(totals.endurance, 80);
    for (final tank in [false, true]) {
      final actual = calc(state, tank: tank);
      final previous = calc(null, tank: tank, old: true);
      expect(actual.totals.asMap(), previous.totals.asMap());
      expect(actual.raw.mastery, previous.raw.mastery);
      expect(actual.raw.endurance, previous.raw.endurance);
      expect(actual.derived.critChancePct, previous.derived.critChancePct);
      expect(calc(null, tank: tank).totals.asMap(), actual.totals.asMap());
    }
  });
  test('individual selection, innate stats, multipliers and reset', () {
    final state = StatModifierContext(datacrons: catalog);
    final fleet = catalog.singleWhere((d) => d.location == 'Fleet');
    final rishi = catalog.singleWhere((d) => d.location == 'Rishi');
    state.setEnabled('class.mastery', false);
    state.setEnabled('class.endurance', false);
    void check(int m, int e) {
      expect(calc(state).totals.mastery, m);
      expect(calc(state).totals.endurance, e);
    }
    check(1374, 1115);
    state.setEnabled(fleet.id, false);
    check(1364, 1105);
    state.setEnabled(fleet.id, true);
    state.setEnabled(rishi.id, false);
    check(1334, 1115);
    for (final d in catalog) { state.setEnabled(d.id, false); }
    check(1150, 1035);
    state.setEnabled(fleet.id, true);
    check(1160, 1045);
    state.setEnabled(fleet.id, false);
    state.setEnabled(rishi.id, true);
    check(1190, 1035);
    state.setEnabled('class.mastery', true);
    state.setEnabled('class.endurance', true);
    expect(calc(state).raw.mastery, closeTo(1190 * 1.05, 1e-9));
    expect(calc(state, tank: true).raw.endurance, closeTo(1035 * 1.10, 1e-9));
    state.selectDiscipline('Darkness / Kinetic Combat');
    expect(state.isEnabled(rishi.id), true);
    expect(state.isEnabled(fleet.id), false);
    state.resetAll();
    expect(catalog.every((d) => state.isEnabled(d.id)), true);
  });
}
