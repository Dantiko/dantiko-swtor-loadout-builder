import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dantiko_lb/data/loadout_transfer.dart';
import 'package:dantiko_lb/models/combat_effect.dart';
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
      combatEffectStacks: {'example.effect': 3},
      shieldTechChoice: ShieldTechChoice.contractedDefense);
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
  String signed(Map wrapper) {
    wrapper['checksum'] = sha256.convert(utf8.encode(jsonEncode(wrapper['payload']))).toString();
    return jsonEncode(wrapper);
  }
  Future<Map> exported() async {
    final id = await repo.saveLoadout(draft(modifiers: state));
    return jsonDecode(await LoadoutTransfer(repo).exportLoadoutToJson(id)) as Map;
  }
  Future<LoadoutFull> imported(Map wrapper) async {
    final target = await repo.createCharacter(name: 'Recipient');
    await LoadoutTransfer(repo).importSingleLoadoutJson(signed(wrapper), targetCharacterId: target);
    return (await repo.getLoadout((await repo.listLoadoutsForCharacter(target)).single.id))!;
  }
  test('v2 round trip preserves snapshot and metadata', () async {
    final wrapper = await exported();
    expect(wrapper['version'], 2);
    final full = await imported(wrapper);
    expect(full.modifierState!.toJson(), state.toJson());
    expect(full.notes, 'Notes');
    expect(full.globals.stimKey, 'STIM_NONE');
  });
  test('v1 import defaults', () async {
    final wrapper = await exported();
    wrapper['version'] = 1;
    (wrapper['payload'] as Map)..remove('modifierState')..remove('modifierFormatVersion');
    expect((await imported(wrapper)).modifierState!.toJson(), LoadoutModifierState().toJson());
  });
  test('checksum mismatch rejects before saving', () async {
    final wrapper = await exported();
    (wrapper['payload'] as Map)['modifierState'] = {};
    await expectLater(LoadoutTransfer(repo).importSingleLoadoutJson(jsonEncode(wrapper), targetCharacterId: character), throwsFormatException);
    expect(await repo.listLoadoutsForCharacter(character), hasLength(1));
  });
  test('unsupported export version rejects', () async {
    final wrapper = await exported();
    wrapper['version'] = 99;
    await expectLater(LoadoutTransfer(repo).importSingleLoadoutJson(signed(wrapper), targetCharacterId: character), throwsFormatException);
    expect(await repo.listLoadoutsForCharacter(character), hasLength(1));
  });
  test('malformed modifier state imports defaults with warning', () async {
    final wrapper = await exported();
    (wrapper['payload'] as Map)['modifierState'] = 'invalid';
    final warning = await LoadoutTransfer(repo).importSingleLoadoutJson(signed(wrapper), targetCharacterId: character);
    expect(warning, isNotNull);
    final rows = await repo.listLoadoutsForCharacter(character);
    final copy = rows.singleWhere((r) => r.name == 'Build (Imported)');
    expect((await repo.getLoadout(copy.id))!.modifierState!.toJson(), LoadoutModifierState().toJson());
  });
}
