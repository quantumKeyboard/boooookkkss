import 'package:data/data.dart';

/// The notes folder's settings. Phase 5 kept them under `annotations.*`; the first read copies a missing `notes.*` key
/// from its old name and never overwrites a key that is set, so existing users keep their folder and their switch.
final class NotesSettings {
  NotesSettings(this.settings);

  final SettingsRepo settings;
  Future<void>? _migrated;

  /// Copies the Phase 5 keys to the notes keys where those are missing (once per instance).
  Future<void> ensureMigrated() => _migrated ??= _migrate();

  Future<void> _migrate() async {
    await _copy(SettingsKeys.annotationsExportFolder, SettingsKeys.notesFolder);
    await _copy(SettingsKeys.annotationsAutoSync, SettingsKeys.notesAutoSync);
  }

  Future<void> _copy(String from, String to) async {
    if (await settings.get(to) != null) return;
    final old = await settings.get(from);
    if (old != null) await settings.put(to, old);
  }

  /// The notes folder (path or SAF tree URI), or null when none was picked.
  Future<String?> folder() async {
    await ensureMigrated();
    final v = await settings.get(SettingsKeys.notesFolder);
    return v == null || v.isEmpty ? null : v;
  }

  /// Remembers the folder. A different folder starts the move into `Books/` over (it may hold Phase 5's flat files).
  Future<void> setFolder(String folder) async {
    await ensureMigrated();
    if (await settings.get(SettingsKeys.notesFolder) != folder) {
      await settings.put(SettingsKeys.notesLayoutVersion, '1');
    }
    await settings.put(SettingsKeys.notesFolder, folder);
  }

  /// Emits the folder now and whenever it changes (null when none is set).
  Stream<String?> watchFolder() async* {
    await ensureMigrated();
    yield* settings
        .watch(SettingsKeys.notesFolder)
        .map((v) => v == null || v.isEmpty ? null : v);
  }

  Future<bool> autoSync() async {
    await ensureMigrated();
    return await settings.get(SettingsKeys.notesAutoSync) == 'true';
  }

  Future<void> setAutoSync(bool on) async {
    await ensureMigrated();
    await settings.put(SettingsKeys.notesAutoSync, on ? 'true' : 'false');
  }

  /// Emits the switch now and whenever it changes.
  Stream<bool> watchAutoSync() async* {
    await ensureMigrated();
    yield* settings.watch(SettingsKeys.notesAutoSync).map((v) => v == 'true');
  }

  /// 1 until the flat exports have been moved into `Books/`, then 2.
  Future<int> layoutVersion() async {
    await ensureMigrated();
    return int.tryParse(
          await settings.get(SettingsKeys.notesLayoutVersion) ?? '',
        ) ??
        1;
  }

  Future<void> setLayoutVersion(int v) async {
    await ensureMigrated();
    await settings.put(SettingsKeys.notesLayoutVersion, '$v');
  }
}
