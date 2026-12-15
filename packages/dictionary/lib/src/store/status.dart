/// Where the dictionary database is, as the app sees it.
sealed class DictionaryStatus {
  const DictionaryStatus();
}

/// No usable database on this device (and none downloading).
final class NotInstalled extends DictionaryStatus {
  const NotInstalled();

  @override
  String toString() => 'NotInstalled';
}

/// A download is running. [total] is null when unknown.
final class Downloading extends DictionaryStatus {
  const Downloading(this.received, this.total);

  final int received;
  final int? total;

  @override
  String toString() => 'Downloading($received/$total)';
}

/// A verified database at [path]; [bundled] when it ships with the app (read-only, never removed).
final class Ready extends DictionaryStatus {
  const Ready(this.path, {required this.bundled});

  final String path;
  final bool bundled;

  @override
  String toString() => 'Ready($path, bundled: $bundled)';
}

/// The last install failed with [reason] (`checksum`, `network`, `disk` or `corrupt`).
final class Failed extends DictionaryStatus {
  const Failed(this.reason, [this.detail]);

  final String reason;
  final String? detail;

  @override
  String toString() => 'Failed($reason${detail == null ? '' : ': $detail'})';
}

/// A download or install that did not finish; nothing half-installed is left behind.
final class DictionaryDownloadFailed implements Exception {
  const DictionaryDownloadFailed(this.reason, [this.detail]);

  /// `checksum` (the bytes are not the published file), `network`, `disk` or `corrupt` (the file is not a database).
  final String reason;
  final String? detail;

  @override
  String toString() =>
      'DictionaryDownloadFailed($reason${detail == null ? '' : ': $detail'})';
}
