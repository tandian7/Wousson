import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/finance/domain/justificatif.dart';

void main() {
  final now = DateTime.utc(2026, 11, 22, 12);

  StoredFile file(String name, {Duration? age}) =>
      StoredFile(name: name, createdAt: age == null ? null : now.subtract(age));

  group('orphanFileNames', () {
    test('retire un fichier sans ligne de plus de dix minutes', () {
      final orphans = orphanFileNames(
        files: [file('a.jpg', age: const Duration(minutes: 11))],
        attachedNames: const {},
        now: now,
      );
      expect(orphans, ['a.jpg']);
    });

    test(
      'epargne un fichier recent : un autre appareil peut etre en cours',
      () {
        final orphans = orphanFileNames(
          files: [file('a.jpg', age: const Duration(minutes: 9))],
          attachedNames: const {},
          now: now,
        );
        expect(orphans, isEmpty);
      },
    );

    test('ne touche jamais un fichier rattache', () {
      final orphans = orphanFileNames(
        files: [file('a.jpg', age: const Duration(days: 30))],
        attachedNames: const {'a.jpg'},
        now: now,
      );
      expect(orphans, isEmpty);
    });

    test('epargne un fichier dont l age est inconnu', () {
      final orphans = orphanFileNames(
        files: [file('a.jpg')],
        attachedNames: const {},
        now: now,
      );
      expect(orphans, isEmpty);
    });

    test('ignore le marqueur de dossier de Storage', () {
      final orphans = orphanFileNames(
        files: [file('.emptyFolderPlaceholder', age: const Duration(days: 1))],
        attachedNames: const {},
        now: now,
      );
      expect(orphans, isEmpty);
    });
  });

  group('poids', () {
    test('3 Mo passent, un octet de plus non', () {
      expect(isJustificatifTooLarge(maxJustificatifBytes), isFalse);
      expect(isJustificatifTooLarge(maxJustificatifBytes + 1), isTrue);
    });
  });
}
