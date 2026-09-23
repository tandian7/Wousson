import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/links/publisher_contact.dart';

/// Le numero que l'application compose est celui que le site publie.
void main() {
  test('le numéro de l’éditeur est celui du site public', () {
    final source = File(
      '${Directory.current.path}/../web/src/content/legal.ts',
    ).readAsStringSync();
    final match = RegExp(r"whatsapp:\s*'([^']+)'").firstMatch(source);

    expect(match, isNotNull, reason: 'PUBLISHER.whatsapp introuvable');
    expect(PublisherContact.phone, match!.group(1));
  });

  test('le lien WhatsApp porte le numéro sans le plus', () {
    final uri = PublisherContact.whatsapp('Bonjour');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/33766633623');
    expect(uri.queryParameters['text'], 'Bonjour');
  });
}
