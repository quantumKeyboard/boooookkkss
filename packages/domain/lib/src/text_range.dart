import 'anchor.dart';

/// A span of text between two [Anchor]s, with optional context (~30 chars)
/// used only to re-anchor when the book file changed.
final class TextRange {
  const TextRange({
    required this.start,
    required this.end,
    this.quote,
    this.prefix,
    this.suffix,
  });

  final Anchor start;
  final Anchor end;
  final String? quote;
  final String? prefix;
  final String? suffix;

  @override
  bool operator ==(Object other) =>
      other is TextRange &&
      other.start == start &&
      other.end == end &&
      other.quote == quote &&
      other.prefix == prefix &&
      other.suffix == suffix;

  @override
  int get hashCode => Object.hash(start, end, quote, prefix, suffix);

  @override
  String toString() =>
      'TextRange(start: $start, end: $end, quote: $quote, '
      'prefix: $prefix, suffix: $suffix)';
}
