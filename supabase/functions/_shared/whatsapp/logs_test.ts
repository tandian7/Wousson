//   cd supabase/tests && npm run test:functions

import { providerError, safeError } from './logs.ts';
import { maskPhone } from './meta.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

Deno.test('safeError : code et message seuls, jamais details ni hint', () => {
  const pg = {
    code: '23503',
    message: 'insert or update violates foreign key constraint',
    details: 'Key (phone)=(+224620000001) is not present',
    hint: 'prix ?',
  };
  egal(safeError(pg), { code: '23503', message: 'insert or update violates foreign key constraint' }, 'postgrest');
});

Deno.test('safeError : un numéro dans le message est masqué', () => {
  const r = safeError(new Error('doublon pour +224620000001 et 33612345678'));
  egal(r.message.includes('620000001'), false, 'numéro avec +');
  egal(r.message.includes('3361234'), false, 'numéro sans +');
  egal(r.message, `doublon pour ${maskPhone('+224620000001')} et ${maskPhone('33612345678')}`, 'masque');
  egal(safeError(new Error('code 1234567 refusé')).message, 'code 1234567 refusé', 'sept chiffres passent');
});

Deno.test('safeError : erreur sans forme connue', () => {
  egal(safeError(null), { message: 'erreur sans message' }, 'null');
  egal(safeError('échec +224620000001'), { message: `échec ${maskPhone('+224620000001')}` }, 'chaîne');
  egal(safeError({ code: 42 }), { code: '42', message: 'erreur sans message' }, 'code numérique');
});

Deno.test('providerError : Meta, code et type de error', () => {
  const meta = JSON.stringify({
    error: { message: 'Recipient +224620000001 not allowed', type: 'OAuthException', code: 131030, fbtrace_id: 'Ab' },
  });
  egal(providerError(400, meta), { http: 400, code: '131030', type: 'OAuthException' }, 'meta');
});

Deno.test('providerError : Brevo, code à la racine, message ignoré', () => {
  const brevo = JSON.stringify({ code: 'invalid_parameter', message: 'email contact@exemple.com invalide' });
  egal(providerError(400, brevo), { http: 400, code: 'invalid_parameter' }, 'brevo');
});

Deno.test('providerError : corps illisible, rien du corps', () => {
  egal(providerError(502, '<html>Bad gateway +224620000001</html>'), { http: 502 }, 'html');
  egal(providerError(500, '"texte"'), { http: 500 }, 'chaîne json');
  egal(providerError(500, ''), { http: 500 }, 'vide');
});
