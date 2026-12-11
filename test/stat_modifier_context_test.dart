import 'package:flutter_test/flutter_test.dart';
import 'package:dantiko_lb/models/stat_modifier.dart';
import 'package:dantiko_lb/models/stat_modifier_context.dart';
import 'package:dantiko_lb/services/stat_modifier_engine.dart';

void main() {
  test('defaults and exclusive guild selection', () {
    final state = StatModifierContext();
    expect(state.enabledIds.length, 9);
    state.setEnabled('guild.critical', true);
    state.setEnabled('guild.alacrity', true);
    expect(state.isEnabled('guild.critical'), false);
    expect(state.isEnabled('guild.alacrity'), true);
    state.resetAll();
    expect(state.enabledIds.length, 9);
  });
  test('discipline change clears combat effects only', () {
    final state = StatModifierContext(definitions: [...globalModifierDefinitions,
      const StatModifier(id: 'test.combat', category: ModifierCategory.combatEffects, label: 'Test', discipline: 'A')]);
    state.setEnabled('test.combat', true);
    expect(state.isEnabled('test.combat'), false);
    state.selectDiscipline('A');
    state.setEnabled('test.combat', true);
    state.setEnabled('class.mastery', false);
    state.selectDiscipline('B');
    expect(state.isEnabled('test.combat'), false);
    expect(state.isEnabled('class.mastery'), false);
  });
  test('class buffs resolve independently and default on without context', () {
    const engine = StatModifierEngine();
    final state = StatModifierContext();
    expect(engine.resolve(null).classCriticalChance, 5.0);
    expect(engine.resolve(state).masteryClassBuff, true);
    expect(engine.resolve(state).enduranceClassBuff, true);
    state.setEnabled('class.mastery', false);
    expect(engine.resolve(state).masteryClassBuff, false);
    expect(engine.resolve(state).enduranceClassBuff, true);
    state.setEnabled('class.endurance', false);
    state.setEnabled('class.critical', false);
    state.setEnabled('class.damage', false);
    expect(engine.resolve(state).enduranceClassBuff, false);
    expect(engine.resolve(state).classCriticalChance, 0.0);
    state.resetAll();
    expect(engine.resolve(state).classCriticalChance, 5.0);
    expect(engine.resolve(state).masteryClassBuff, true);
  });
  test('foundation engine contributes no ratings', () {
    expect(const StatModifierEngine().resolve(StatModifierContext()).ratings.asMap().values.every((v) => v == 0), true);
  });
}
