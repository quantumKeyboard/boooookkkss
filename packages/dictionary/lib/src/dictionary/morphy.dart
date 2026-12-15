/// WordNet's morphological processing (`morphy`): the detachment rules and the lookup procedure. Pure.
library;

/// Detachment rules per part-of-speech letter: a suffix and what replaces it.
const morphyRules = <String, List<(String, String)>>{
  'n': [
    ('s', ''),
    ('ses', 's'),
    ('ves', 'f'),
    ('xes', 'x'),
    ('zes', 'z'),
    ('ches', 'ch'),
    ('shes', 'sh'),
    ('men', 'man'),
    ('ies', 'y'),
  ],
  'v': [
    ('s', ''),
    ('ies', 'y'),
    ('es', 'e'),
    ('es', ''),
    ('ed', 'e'),
    ('ed', ''),
    ('ing', 'e'),
    ('ing', ''),
  ],
  'a': [('er', ''), ('est', ''), ('er', 'e'), ('est', 'e')],
  'r': [],
};

/// [forms] with every applicable rule of [pos] applied once.
List<String> applyRules(Iterable<String> forms, String pos) => [
  for (final form in forms)
    for (final (old, replacement) in morphyRules[pos]!)
      if (form.length > old.length && form.endsWith(old))
        form.substring(0, form.length - old.length) + replacement,
];

/// The lemmas of [form] for part of speech [pos], best first. [inIndex] says whether a word is a lemma of that part of
/// speech; [exceptions] gives the irregular lemmas of a form (empty when none). This is NLTK's and WordNet's procedure:
/// the exception list, then one round of rules (the word itself first), then more rounds until something matches.
List<String> morphy(
  String form,
  String pos, {
  required bool Function(String word) inIndex,
  required List<String> Function(String form) exceptions,
}) {
  List<String> keep(Iterable<String> forms) => [
    for (final f in forms.toSet())
      if (inIndex(f)) f,
  ];
  final irregular = exceptions(form);
  if (irregular.isNotEmpty) return keep([form, ...irregular]);
  var forms = applyRules([form], pos);
  final first = keep([form, ...forms]);
  if (first.isNotEmpty) return first;
  // WordNet applies the rules repeatedly (e.g. "unhappier"); a few rounds are enough.
  for (var round = 0; round < 3 && forms.isNotEmpty; round++) {
    forms = applyRules(forms, pos);
    final found = keep(forms);
    if (found.isNotEmpty) return found;
  }
  return const [];
}

final _edge = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);
final _gaps = RegExp(r'[\s_]+');

/// The normal form of a query: trimmed, lower-case, straight apostrophes, no edge punctuation, one space between words.
String normaliseQuery(String word) => word
    .replaceAll('’', "'")
    .replaceAll('‘', "'")
    .replaceAll(_gaps, ' ')
    .replaceAll(_edge, '')
    .toLowerCase();
