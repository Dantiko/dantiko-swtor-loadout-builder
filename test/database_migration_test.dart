import 'dart:io';
import 'package:dantiko_lb/data/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late String path;
  Database? db;
  setUpAll(() { sqfliteFfiInit(); databaseFactory = databaseFactoryFfi; });
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dantiko_migration_');
    path = p.join(dir.path, 'test.db');
  });
  tearDown(() async { await db?.close(); db = null; await dir.delete(recursive: true); });

  Future<void> seed(int version, {bool partial = false}) async {
    final old = await openDatabase(path, version: version, onCreate: (d, _) async {
      await d.execute('CREATE TABLE characters (id INTEGER PRIMARY KEY, name TEXT NOT NULL)');
      await d.execute('CREATE TABLE loadouts (id INTEGER PRIMARY KEY, character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE, name TEXT NOT NULL)');
      await d.execute('CREATE TABLE loadout_slots (loadout_id INTEGER NOT NULL REFERENCES loadouts(id) ON DELETE CASCADE, slot TEXT NOT NULL, rating INTEGER NOT NULL, focus TEXT NOT NULL, augment_key TEXT NOT NULL, preferred_profile TEXT NOT NULL, crystal_key TEXT${version == 3 || partial ? ', relic_effect TEXT' : ''}${version == 3 ? ', relic_active INTEGER NOT NULL DEFAULT 0' : ''}, PRIMARY KEY(loadout_id, slot))');
      await d.execute('CREATE TABLE loadout_globals (loadout_id INTEGER PRIMARY KEY REFERENCES loadouts(id) ON DELETE CASCADE, stim_key TEXT NOT NULL${version >= 2 || partial ? ', crystal_main_key TEXT NOT NULL' : ''}${version >= 2 ? ', crystal_off_key TEXT NOT NULL' : ''})');
      await d.insert('characters', {'id': 7, 'name': 'Character'});
      await d.insert('loadouts', {'id': 12, 'character_id': 7, 'name': 'Build'});
      await d.insert('loadout_slots', {'loadout_id': 12, 'slot': 'RELIC_1', 'rating': 344, 'focus': 'NONE', 'augment_key': 'AUG_NONE', 'preferred_profile': 'DPS', if (version == 3 || partial) 'relic_effect': 'saved_effect', if (version == 3) 'relic_active': 1});
      await d.insert('loadout_globals', {'loadout_id': 12, 'stim_key': 'saved_stim', if (version >= 2 || partial) 'crystal_main_key': 'saved_main', if (version >= 2) 'crystal_off_key': 'saved_off'});
    });
    await old.close();
  }

  test('fresh v4 database and cascade constraints', () async {
    db = await AppDatabase.openAtPath(path);
    final d = db!;
    expect(await d.getVersion(), 4);
    await d.insert('characters', {'id': 7, 'name': 'Character', 'created_at': 1, 'updated_at': 1});
    await d.insert('loadouts', {'id': 12, 'character_id': 7, 'name': 'Build', 'created_at': 1, 'updated_at': 1});
    await expectLater(d.insert('loadout_modifiers', {'loadout_id': 99, 'format_version': 1, 'modifier_state': '{}'}), throwsA(isA<DatabaseException>()));
    await d.insert('loadout_modifiers', {'loadout_id': 12, 'format_version': 1, 'modifier_state': '{}'});
    await d.delete('characters', where: 'id = ?', whereArgs: [7]);
    expect(await d.query('loadout_modifiers'), isEmpty);
    expect(await d.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  for (final scenario in [(1, false), (1, true), (2, false), (2, true), (3, false)]) {
    test('upgrade v${scenario.$1}, partial=${scenario.$2}, preserves data and reopens', () async {
      final (version, partial) = scenario;
      await seed(version, partial: partial);
      db = await AppDatabase.openAtPath(path);
      final d = db!;
      expect(await d.getVersion(), 4);
      expect((await d.query('characters')).single['id'], 7);
      expect((await d.query('loadouts')).single['id'], 12);
      final slot = (await d.query('loadout_slots')).single;
      expect(slot['rating'], 344);
      expect(slot['relic_effect'], version == 3 || partial ? 'saved_effect' : null);
      expect(slot['relic_active'], version == 3 ? 1 : 0);
      final globals = (await d.query('loadout_globals')).single;
      expect(globals['stim_key'], 'saved_stim');
      expect(globals['crystal_main_key'], version >= 2 || partial ? 'saved_main' : 'CRYSTAL_NONE');
      expect(globals['crystal_off_key'], version >= 2 ? 'saved_off' : 'CRYSTAL_NONE');
      expect(await d.query('loadout_modifiers'), isEmpty);
      await d.insert('loadout_modifiers', {'loadout_id': 12, 'format_version': 1, 'modifier_state': '{}'});
      await d.close(); db = null;
      db = await AppDatabase.openAtPath(path);
      expect((await db!.query('loadout_modifiers')).single['modifier_state'], '{}');
      expect(await db!.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await db!.delete('loadouts', where: 'id = ?', whereArgs: [12]);
      expect(await db!.query('loadout_modifiers'), isEmpty);
      expect(await db!.query('loadout_slots'), isEmpty);
      expect(await db!.query('loadout_globals'), isEmpty);
    });
  }
}
