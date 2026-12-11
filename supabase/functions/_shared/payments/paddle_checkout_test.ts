import { publicConfig } from './paddle.ts';

function assertEquals<T>(obtenu: T, attendu: T): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

Deno.test('jeton de bac à sable : rendu avec l’environnement sandbox', () => {
  assertEquals(publicConfig({ token: 'test_abc' }), {
    clientToken: 'test_abc',
    environment: 'sandbox',
  });
});

Deno.test('jeton de production avec la clé de production', () => {
  assertEquals(publicConfig({ token: 'live_abc', environment: 'production' }), {
    clientToken: 'live_abc',
    environment: 'production',
  });
});

Deno.test('un jeton d’un autre environnement que le serveur n’est pas rendu', () => {
  assertEquals(publicConfig({ token: 'live_abc' }), null);
  assertEquals(publicConfig({ token: 'test_abc', environment: 'production' }), null);
});

Deno.test('sans jeton, ou vide, rien n’est rendu', () => {
  assertEquals(publicConfig({}), null);
  assertEquals(publicConfig({ token: '  ' }), null);
});
