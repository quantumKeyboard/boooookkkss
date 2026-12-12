import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  group('partialHash', () {
    // Golden values computed independently with `sha256sum` over
    // (8-byte big-endian size ‖ head ‖ tail). Book identity is persisted and
    // names objects in R2, so these must never change.
    test('empty file hashes the 8-byte zero size alone', () {
      expect(
        partialHash(size: 0, head: const <int>[], tail: const <int>[]),
        'af5570f5a1810b7af78caf4bc70a660f0df51e42baf91d4de5b2328de0e83dfc',
      );
    });

    test('small file: head and tail are both the whole file', () {
      const abc = [0x61, 0x62, 0x63];
      expect(
        partialHash(size: 3, head: abc, tail: abc),
        'b114612d4dfd9155cd0ae89378476c09993c3600110f35b265dcbdc9074335dc',
      );
    });

    test('file under 64 KB: head and tail are the whole file', () {
      final bytes = 'abcdefghij'.codeUnits;
      expect(
        partialHash(size: 10, head: bytes, tail: bytes),
        'ed1d963a494f5fa3df6a4d46ac0f2c66df06084823ef881ff4aee3cf67ff3cb4',
      );
    });

    test('file over 128 KB: size, then head, then tail', () {
      // sha256sum over 00 00 00 00 00 03 0D 40 (200000) ‖ 64 KB of 0x01 ‖
      // 64 KB of 0x02.
      expect(
        partialHash(
          size: 200000,
          head: List<int>.filled(partialHashChunkBytes, 1),
          tail: List<int>.filled(partialHashChunkBytes, 2),
        ),
        '8f7b965aa588ec8cdc9c6975ef88d56b20dffc29b83790813d887a731d729436',
      );
    });

    test('large file: same head and tail but a different size gives a '
        'different hash', () {
      final head = List<int>.filled(partialHashChunkBytes, 1);
      final tail = List<int>.filled(partialHashChunkBytes, 2);
      final a = partialHash(size: 200000, head: head, tail: tail);
      final b = partialHash(size: 200001, head: head, tail: tail);
      expect(a, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(a, isNot(b));
    });

    test('head and tail are not interchangeable', () {
      final x = List<int>.filled(partialHashChunkBytes, 1);
      final y = List<int>.filled(partialHashChunkBytes, 2);
      expect(
        partialHash(size: 200000, head: x, tail: y),
        isNot(partialHash(size: 200000, head: y, tail: x)),
      );
    });

    test('rejects head or tail of the wrong length for the size', () {
      final chunk = List<int>.filled(partialHashChunkBytes, 0);
      // Big file but a short head.
      expect(
        () => partialHash(size: 200000, head: const [1], tail: chunk),
        throwsArgumentError,
      );
      // Big file but a short tail.
      expect(
        () => partialHash(size: 200000, head: chunk, tail: const [1]),
        throwsArgumentError,
      );
      // Small file: head must be the whole file.
      expect(
        () => partialHash(size: 3, head: const [1, 2], tail: const [1, 2, 3]),
        throwsArgumentError,
      );
      expect(
        () => partialHash(size: -1, head: const <int>[], tail: const <int>[]),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'size')),
      );
    });
  });
}
