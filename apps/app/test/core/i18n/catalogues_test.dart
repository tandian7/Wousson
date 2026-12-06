import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les deux catalogues disent la même chose (ADR-022).
///
/// Une clé présente en français et absente en anglais afficherait le texte
/// français à un lecteur anglophone, sans que rien ne le signale.
void main() {
  Map<String, dynamic> lire(String langue) =>
      jsonDecode(File('lib/l10n/app_$langue.arb').readAsStringSync())
          as Map<String, dynamic>;

  Set<String> cles(Map<String, dynamic> arb) =>
      arb.keys.where((cle) => !cle.startsWith('@')).toSet();

  final fr = lire('fr');
  final en = lire('en');

  test('chaque clé existe dans les deux langues', () {
    expect(cles(en).difference(cles(fr)), isEmpty, reason: 'absentes en fr');
    expect(cles(fr).difference(cles(en)), isEmpty, reason: 'absentes en en');
  });

  test('aucune traduction anglaise n’est vide ni recopiée du français', () {
    final suspects = <String>[
      for (final cle in cles(fr))
        if ((en[cle] as String).trim().isEmpty ||
            (en[cle] == fr[cle] && !_identiqueAdmis.contains(cle)))
          '$cle : « ${en[cle]} »',
    ];
    expect(suspects, isEmpty, reason: suspects.join('\n'));
  });

  test('les paramètres sont les mêmes dans les deux langues', () {
    final motif = RegExp(r'\{(\w+)');
    final ecarts = <String>[
      for (final cle in cles(fr))
        if (!_memes(
          motif.allMatches(fr[cle] as String).map((m) => m.group(1)).toSet(),
          motif.allMatches(en[cle] as String).map((m) => m.group(1)).toSet(),
        ))
          cle,
    ];
    expect(ecarts, isEmpty, reason: ecarts.join('\n'));
  });
}

bool _memes(Set<String?> a, Set<String?> b) =>
    a.length == b.length && a.containsAll(b);

/// Les mots qui s'écrivent pareil dans les deux langues.
const Set<String> _identiqueAdmis = <String>{
  'billMethodPrice',
  'currencyEur',
  'docCorrection',
  'docTotal',
  'expColDate',
  'expTotal',
  'finActions',
  'finExpDescription',
  'finExpTransport',
  'finPayMtnMoney',
  'finPayOrangeMoney',
  'finPayWave',
  'invActions',
  'invColDate',
  'invColType',
  'invPerPage',
  'invStateNormal',
  'lsNote',
  'navContact',
  'navFinances',
  'navOrganisation',
  'navProduction',
  'navSupport',
  'navWhatsapp',
  'notifChannelSms',
  'platFarmActive',
  'platFarmsAndMembers',
  'platOrganisation',
  'prodTotal',
  'remindSms',
  'remindWhatsapp',
  'settingsTabNotifications',
  'teamInvitations',
  'unitDose',
  'unitDosePlural',
  'unitKilogramPlural',
  'unitLitre',
  'unitLitrePlural',
  'unitTonne',
  'unitTonnePlural',
};
