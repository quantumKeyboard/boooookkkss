import 'package:domain/domain.dart';

/// Where [at] is, for people: the last outline entry at or before it ("Chapter 3"), and for fixed-layout books the
/// page ("p. 12"). Empty outline: "Part N" (reflowable chapter) or just the page.
String locationLabel(
  List<OutlineItem> outline,
  Anchor at, {
  required bool fixedLayout,
}) {
  String? title;
  for (final item in outline) {
    final t = item.target;
    final before =
        t.chapter < at.chapter ||
        (t.chapter == at.chapter && t.offset <= at.offset);
    if (before) title = item.title.trim();
  }
  final page = 'p. ${at.chapter + 1}';
  if (fixedLayout) {
    return title == null || title.isEmpty ? page : '$title · $page';
  }
  return title == null || title.isEmpty ? 'Part ${at.chapter + 1}' : title;
}
