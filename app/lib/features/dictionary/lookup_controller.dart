import 'package:dictionary/dictionary.dart';
import 'package:flutter/foundation.dart';

/// What the lookup popup shows.
sealed class LookupState {
  const LookupState();
}

/// Waiting for the dictionary to open or answer.
final class LookupLoading extends LookupState {
  const LookupLoading(this.word);

  final String word;
}

/// WordNet's entry for the word.
final class LookupFound extends LookupState {
  const LookupFound(this.entry);

  final Entry entry;
}

/// The word is not in WordNet.
final class LookupNoEntry extends LookupState {
  const LookupNoEntry(this.word);

  final String word;
}

/// No database on this device (Android before the first download).
final class LookupNotInstalled extends LookupState {
  const LookupNotInstalled(this.word);

  final String word;
}

/// The database is downloading; [fraction] is null while its size is unknown.
final class LookupDownloading extends LookupState {
  const LookupDownloading(this.word, this.received, this.total);

  final String word;
  final int received;
  final int? total;

  double? get fraction {
    final t = total;
    return t == null || t <= 0 ? null : (received / t).clamp(0.0, 1.0);
  }
}

/// The download or the lookup failed: [reason] is `checksum`, `network`, `disk`, `corrupt` or `lookup`.
final class LookupFailed extends LookupState {
  const LookupFailed(this.word, this.reason, [this.detail]);

  final String word;
  final String reason;
  final String? detail;
}

/// The state machine of one lookup popup: the word asked for (with a trail of earlier ones, for synonym taps), the
/// dictionary and the database status as the app reports them, and the answer. The popup feeds it from the providers
/// (`attachDictionary`, `attachStatus`); the controller never reaches for them itself, so it is plain to test.
final class LookupController extends ChangeNotifier {
  LookupController({required String word, required this.install})
    : _trail = [word];

  /// Starts the download (the app's `dictionaryInstallProvider`). A failure shows through the status.
  final Future<void> Function() install;

  final List<String> _trail;
  Dictionary? _dictionary;
  DictionaryStatus? _status;
  Entry? _entry;
  var _missing = false;
  String? _error;
  var _token = 0;
  var _disposed = false;

  /// The word being shown.
  String get word => _trail.last;

  bool get canGoBack => _trail.length > 1;

  LookupState get state {
    if (_error != null) return LookupFailed(word, 'lookup', _error);
    if (_dictionary != null) {
      final e = _entry;
      if (e != null) return LookupFound(e);
      return _missing ? LookupNoEntry(word) : LookupLoading(word);
    }
    return switch (_status) {
      NotInstalled() => LookupNotInstalled(word),
      Downloading(:final received, :final total) => LookupDownloading(
        word,
        received,
        total,
      ),
      Failed(:final reason, :final detail) => LookupFailed(
        word,
        reason,
        detail,
      ),
      _ => LookupLoading(word),
    };
  }

  /// The dictionary the app has open now, or null while there is none.
  void attachDictionary(Dictionary? dictionary) {
    if (identical(dictionary, _dictionary)) return;
    _dictionary = dictionary;
    _restart();
  }

  /// The database status (null until it is known).
  void attachStatus(DictionaryStatus? status) {
    _status = status;
    _notify();
  }

  /// Looks [word] up (a synonym tapped in the popup); [back] returns to the previous word.
  void lookup(String word) {
    _trail.add(word);
    _restart();
  }

  void back() {
    if (!canGoBack) return;
    _trail.removeLast();
    _restart();
  }

  Future<void> download() async {
    try {
      await install();
    } on DictionaryDownloadFailed {
      // the status stream reports it (Failed), and the popup shows the reason
    }
  }

  void _restart() {
    _entry = null;
    _missing = false;
    _error = null;
    _token++;
    if (_dictionary != null) _run(_token, word, _dictionary!);
    _notify();
  }

  Future<void> _run(int token, String asked, Dictionary dictionary) async {
    try {
      final e = await dictionary.lookup(asked);
      if (_disposed || token != _token) return;
      _entry = e;
      _missing = e == null;
    } on Object catch (e) {
      if (_disposed || token != _token) return;
      _error = '$e';
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}
