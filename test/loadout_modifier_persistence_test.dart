import 'dart:io';
import 'package:dantiko_lb/data/app_database.dart';
import 'package:dantiko_lb/data/loadout_repository.dart';
import 'package:dantiko_lb/models/loadout_modifier_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late Database db;
  late LoadoutRepository repo;
  late int character;
  final state = LoadoutModifierState(modifierOverrides: {'class.mastery': false},
      combatEffectStacks: {'example.effect': 3});
  setUpAll(() { sqfliteFfiInit(); databaseFactory = databaseFactoryFfi; });
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('modifier_persistence_');
    db = await AppDatabase.openAtPath('${dir.path}/test.db');
    repo = LoadoutRepository(database: db);
    character = await repo.createCharacter(name: 'Test');
  });
  tearDown(() async { await db.close(); await dir.delete(recursive: true); });
  LoadoutDraft draft({int? id, LoadoutModifierState? modifiers}) => LoadoutDraft(
    id: id, characterId: character, name: 'Build', combatStyle: null,
    discipline: null, role: null, notes: 'Notes', stimKey: 'STIM_NONE',
    crystalMainKey: 'CRYSTAL_NONE', crystalOffKey: 'CRYSTAL_NONE',
    slotRows: [], modifierState: modifiers);
  Future<void> overwrite(int id, LoadoutModifierState modifiers) => repo.overwriteLoadoutBuild(
    loadoutId: id, combatStyle: null, discipline: null, stimKey: 'STIM_NONE',
    crystalMainKey: 'CRYSTAL_NONE', crystalOffKey: 'CRYSTAL_NONE',
    slotRows: [], modifierState: modifiers);
  test('save, reopen, and read snapshot', () async {
    final id = await repo.saveLoadout(draft(modifiers: state));
    await db.close();
    db = await AppDatabase.openAtPath('${dir.path}/test.db');
    repo = LoadoutRepository(database: db);
    expect((await repo.getLoadout(id))!.modifierState!.toJson(), state.toJson());
  });
  test('overwrite and draft update replace snapshot', () async {
    final id = await repo.saveLoadout(draft(modifiers: state));
    await overwrite(id, LoadoutModifierState());
    expect((await repo.getLoadout(id))!.modifierState!.modifierOverrides, isEmpty);
    await repo.saveLoadout(draft(id: id, modifiers: state));
    expect((await repo.getLoadout(id))!.modifierState!.toJson(), state.toJson());
  });
  test('duplicate is independent and metadata edit preserves snapshot', () async {
    final id = await repo.saveLoadout(draft(modifiers: state));
    final copy = await repo.duplicateLoadout(id);
    await repo.updateLoadoutMeta(loadoutId: copy, name: 'Renamed');
    await overwrite(id, LoadoutModifierState());
    expect((await repo.getLoadout(copy))!.modifierState!.toJson(), state.toJson());
    expect((await repo.getLoadout(copy))!.meta.name, 'Renamed');
  });
  test('legacy and corrupt snapshots fall back to defaults', () async {
    final id = await repo.saveLoadout(draft());
    final legacy = (await repo.getLoadout(id))!;
    expect(legacy.modifierWarning, isNull);
    expect(legacy.modifierState!.modifierOverrides, isEmpty);
    await db.insert('loadout_modifiers', {'loadout_id': id, 'format_version': 1, 'modifier_state': 'invalid'});
    final corrupt = (await repo.getLoadout(id))!;
    expect(corrupt.modifierWarning, isNotNull);
    expect(corrupt.modifierState!.combatEffectStacks, isEmpty);
  });
  test('deletion cascades for loadouts and characters', () async {
    final id = await repo.saveLoadout(draft(modifiers: state));
    await repo.duplicateLoadout(id);
    await repo.deleteLoadout(id);
    expect(await db.query('loadout_modifiers'), hasLength(1));
    await repo.deleteCharacter(character);
    expect(await db.query('loadout_modifiers'), isEmpty);
  });
}
