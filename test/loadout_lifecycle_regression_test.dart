import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:dantiko_lb/data/app_database.dart';
import 'package:dantiko_lb/data/loadout_repository.dart';
import 'package:dantiko_lb/data/loadout_transfer.dart';
import 'package:dantiko_lb/models/loadout_modifier_state.dart';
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
  late AssetRepository assets;
  late Directory dir;
  late Database db;
  late LoadoutRepository repo;
  late int character;
  const style = 'Powertech / Vanguard';
  const spec = 'Shield Tech / Shield Specialist';
  const slots = [
    LoadoutSlotRow(slot: GearSlot.HEAD, rating: 344, focus: StatFocus.SHIELD, augmentKey: 'AUG_318_MASTERY', preferredProfile: PreferredProfile.TANK, crystalKey: null),
    LoadoutSlotRow(slot: GearSlot.OFF_HAND, rating: 344, focus: StatFocus.ABSORB, augmentKey: 'AUG_NONE', preferredProfile: PreferredProfile.TANK, crystalKey: null),
    LoadoutSlotRow(slot: GearSlot.RELIC_1, rating: 344, focus: StatFocus.NONE, augmentKey: 'AUG_NONE', preferredProfile: PreferredProfile.DPS, crystalKey: null, relicEffect: RelicEffectType.masteryProc, relicActive: true),
    LoadoutSlotRow(slot: GearSlot.RELIC_2, rating: 344, focus: StatFocus.SHIELD, augmentKey: 'AUG_NONE', preferredProfile: PreferredProfile.TANK, crystalKey: null, relicEffect: RelicEffectType.shieldPassive),
  ];
  late LoadoutModifierState state;
  setUpAll(() async {
    sqfliteFfiInit(); databaseFactory = databaseFactoryFfi;
    assets = await AssetRepository.load();
    state = LoadoutModifierState(modifierOverrides: {'class.mastery': false, 'companion.health': false, assets.datacrons!.first.id: false, 'guild.critical': true}, combatEffectStacks: {'combat.all.all.unlimited_power': 1, 'combat.all.all.supercharged_celerity': 1, 'combat.all.all.tactical_superiority': 1, 'combat.powertech.shield_tech.heat_blast': 1, 'combat.powertech.shield_tech.skill_tree_choice_contracted_defense': 3}, shieldTechChoice: ShieldTechChoice.contractedDefense);
  });
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('loadout_lifecycle_');
    db = await AppDatabase.openAtPath('${dir.path}/test.db');
    repo = LoadoutRepository(database: db);
    character = await repo.createCharacter(name: 'Original');
  });
  tearDown(() async { await db.close(); await dir.delete(recursive: true); });
  LoadoutDraft draft() => LoadoutDraft(characterId: character, name: 'Tank', combatStyle: style, discipline: spec, role: 'Tank', notes: 'Lifecycle', stimKey: 'STIM_MASTERY', crystalMainKey: 'CRYSTAL_MASTERY', crystalOffKey: 'CRYSTAL_CRITICAL', slotRows: slots, modifierState: state);
  List<Object?> calculate(Iterable<LoadoutSlotRow> rows, LoadoutModifierState snapshot, String? s, String? d, GlobalSelection globals) {
    final modifiers = StatModifierContext(datacrons: assets.datacrons!);
    final combat = CombatEffectContext(assets.combatEffects);
    snapshot.restore(modifiers, combat, combatStyle: s, discipline: d);
    expect(LoadoutModifierState.capture(modifiers, combat).toJson(), snapshot.toJson());
    final result = computeTotals(repo: assets, specContext: SelectedSpecContext(combatStyle: s, discipline: d), modifierContext: modifiers, combatEffectContext: combat, slots: [for (final r in rows) SlotSelection(slot: r.slot, rating: r.rating, focus: r.focus, augmentKey: r.augmentKey, preferredProfile: r.preferredProfile, relicEffect: r.relicEffect, relicActive: r.relicActive)], globals: globals);
    expect(result.warnings, isEmpty);
    final v = result.derived;
    return [result.totals.asMap(), result.raw.mastery, result.raw.endurance, v.maxHealth, v.accuracyPct, v.alacrityPct, v.critChancePct, v.critMultiplierPct, v.defenseChancePct, v.shieldChancePct, v.absorbPct];
  }
  List<Object?> fromFull(LoadoutFull f) => calculate(f.slots.values, f.modifierState!, f.meta.combatStyle, f.meta.discipline, GlobalSelection(stimKey: f.globals.stimKey, crystalMainKey: f.globals.crystalMainKey, crystalOffKey: f.globals.crystalOffKey));
  test('equipped build survives save, restart, export, import and duplication', () async {
    final expected = calculate(slots, state, style, spec, const GlobalSelection(stimKey: 'STIM_MASTERY', crystalMainKey: 'CRYSTAL_MASTERY', crystalOffKey: 'CRYSTAL_CRITICAL'));
    final id = await repo.saveLoadout(draft());
    await db.close();
    db = await AppDatabase.openAtPath('${dir.path}/test.db');
    repo = LoadoutRepository(database: db);
    expect(fromFull((await repo.getLoadout(id))!), expected);
    final transfer = LoadoutTransfer(repo);
    final exported = await transfer.exportLoadoutToJson(id);
    final target = await repo.createCharacter(name: 'Recipient');
    expect(await transfer.importSingleLoadoutJson(exported, targetCharacterId: target), isNull);
    final imported = (await repo.listLoadoutsForCharacter(target)).single.id;
    final copy = await repo.duplicateLoadout(imported);
    for (final key in [imported, copy]) {
      final f = (await repo.getLoadout(key))!;
      expect(f.modifierState!.toJson(), state.toJson());
      expect(f.notes, 'Lifecycle');
      expect(f.slots[GearSlot.RELIC_1]!.relicActive, isTrue);
      expect(fromFull(f), expected);
    }
    await repo.overwriteLoadoutBuild(loadoutId: imported, combatStyle: style, discipline: spec, stimKey: 'STIM_NONE', crystalMainKey: 'CRYSTAL_NONE', crystalOffKey: 'CRYSTAL_NONE', slotRows: [], modifierState: LoadoutModifierState());
    expect((await repo.getLoadout(imported))!.modifierState!.combatEffectStacks, isEmpty);
    expect(fromFull((await repo.getLoadout(copy))!), expected);
    expect(fromFull((await repo.getLoadout(id))!), expected);
    await repo.deleteCharacter(target);
    expect(await db.query('loadout_modifiers'), hasLength(1));
    expect(fromFull((await repo.getLoadout(id))!), expected);
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });
  test('failed modifier write rolls back entire overwrite', () async {
    final id = await repo.saveLoadout(draft());
    final before = (await repo.getLoadout(id))!;
    await db.execute("CREATE TRIGGER reject_modifier BEFORE INSERT ON loadout_modifiers BEGIN SELECT RAISE(ABORT, 'test failure'); END");
    await expectLater(repo.overwriteLoadoutBuild(loadoutId: id, combatStyle: null, discipline: null, stimKey: 'STIM_NONE', crystalMainKey: 'CRYSTAL_NONE', crystalOffKey: 'CRYSTAL_NONE', slotRows: [], modifierState: LoadoutModifierState()), throwsA(isA<DatabaseException>()));
    final after = (await repo.getLoadout(id))!;
    expect(after.meta.combatStyle, before.meta.combatStyle);
    expect(after.meta.discipline, before.meta.discipline);
    expect(after.modifierState!.toJson(), before.modifierState!.toJson());
    expect(fromFull(after), fromFull(before));
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });
}
