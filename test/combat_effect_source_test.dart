import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/combat_effect.dart';

void main() {
  final expected = (jsonDecode(File('test/fixtures/combat_effects_source.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final actual = (jsonDecode(File('assets/data/combat_effects.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final effects = CombatEffect.parse(actual);
  test('catalog contains exactly the approved source IDs', () {
    expect(actual.length, expected.length);
    expect(actual.map((e) => e['id']).toSet(), expected.map((e) => e['id']).toSet());
  });
  for (final row in expected) {
    final id = row['id'] as String;
    test('source fidelity: $id', () {
      expect(actual.singleWhere((e) => e['id'] == id), equals(row));
      final effect = effects.singleWhere((e) => e.id == id);
      expect(effect.maxStacks, row['maxStacks']);
      expect(effect.bonuses.map((k,v) => MapEntry(k.name,v)), equals(row['bonuses']));
      expect(effect.tooltip, row['tooltip']);
    });
  }
}
