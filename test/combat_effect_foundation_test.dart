import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/combat_effect.dart';
import 'package:dantiko_lb/services/asset_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raw = jsonDecode(File('assets/data/combat_effects.json').readAsStringSync()) as List<dynamic>;
  final effects = CombatEffect.parse(raw);
  test('catalog integrity', () {
    expect(effects.length, 49);
    expect(effects.where((e) => e.isRaidBuff).length, 3);
    expect(effects.where((e) => e.maxStacks > 1).length, 13);
    expect(effects.expand((e) => e.bonuses.keys).toSet(), CombatStat.values.toSet());
    expect(effects.where((e) => e.effectName == 'Aegis Assault / Warding Strike').length, 1);
    expect(effects.singleWhere((e) => e.effectName.startsWith('Focal Lightning')).maxStacks, 5);
    expect(() => CombatEffect.parse([...raw, raw.first]), throwsFormatException);
  });
  test('all effects start off and enforce stack bounds', () {
    final state = CombatEffectStacks(effects);
    for (final effect in effects) {
      expect(state.stacksFor(effect.id), 0);
      state.setStacks(effect.id, effect.maxStacks);
      expect(state.stacksFor(effect.id), effect.maxStacks);
      expect(() => state.setStacks(effect.id, effect.maxStacks + 1), throwsRangeError);
      expect(() => state.setStacks(effect.id, -1), throwsRangeError);
      state.setStacks(effect.id, 0);
      expect(state.activeStacks.containsKey(effect.id), false);
    }
    expect(() => state.setStacks('unknown', 1), throwsArgumentError);
    state.setStacks(effects.first.id, 1);
    state.reset();
    expect(state.activeStacks, isEmpty);
  });
  test('repository loads bundled combat catalog', () async {
    final repo = await AssetRepository.load();
    expect(repo.combatEffects.length, 49);
    expect(repo.datacrons!.length, 69);
  });
}
