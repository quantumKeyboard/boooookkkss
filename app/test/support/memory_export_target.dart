import 'package:boooookkkss/features/annotations/export_target.dart';

/// An [ExportTarget] held in memory: a folder with files and subfolders, for tests.
final class MemoryExportTarget implements ExportTarget {
  MemoryExportTarget([this.name = 'memory']);

  final String name;
  final files = <String, String>{};
  final folders = <String, MemoryExportTarget>{};

  @override
  String get label => name;

  @override
  Future<void> write(String fileName, String content) async {
    files[fileName] = content;
  }

  @override
  Future<ExportTarget> subfolder(String name) async =>
      folders.putIfAbsent(name, () => MemoryExportTarget('$label/$name'));

  @override
  Future<List<String>> list() async => files.keys.toList();

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> delete(String name) async {
    files.remove(name);
  }

  /// The subfolder [name] as a [MemoryExportTarget]; null when it was never created.
  MemoryExportTarget? folder(String name) => folders[name];
}
