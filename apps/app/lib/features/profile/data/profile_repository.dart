import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../domain/user_profile.dart';

/// Lecture et ecriture du profil personnel.
///
/// LIT ET ECRIT SUPABASE, RIEN D'AUTRE (ADR-008). Aucun cache, aucune file :
/// sans reseau, l'appel echoue et l'ecran le dit.
///
/// L'ISOLATION N'EST PAS ICI. `profiles_update` borne l'ecriture a
/// `id = auth.uid()`. Le `eq('id', ...)` ci-dessous ne fait que designer la
/// ligne : meme sans lui, PostgreSQL refuserait celle d'un autre.
class ProfileRepository {
  const ProfileRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Profil du compte connecte.
  ///
  /// Retourne `null` quand personne n'est connecte, l'appelant n'a alors
  /// rien a afficher, et ce n'est pas une erreur.
  Future<UserProfile?> current() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    final row = await _client
        .from('profiles')
        .select('id, full_name, phone, avatar_path, locale')
        .eq('id', userId)
        .maybeSingle();

    return row == null ? null : UserProfile.fromRow(row);
  }

  /// Met a jour le nom et le telephone.
  ///
  /// UNE CHAINE VIDE DEVIENT `null`. « Aucun telephone » et « le telephone
  /// est la chaine vide » sont la meme chose pour un humain, et deux choses
  /// differentes pour une requete. On n'en garde qu'une.
  Future<void> updateIdentity({String? fullName, String? phone}) async {
    final userId = _requireUser();

    await _client
        .from('profiles')
        .update(<String, Object?>{
          'full_name': _blankToNull(fullName),
          'phone': _blankToNull(phone),
        })
        .eq('id', userId);
  }

  /// Enregistre la langue du compte (ADR-022). `profiles_update` borne
  /// l'ecriture a son propre profil, et une contrainte a `fr` ou `en`.
  Future<void> updateLocale(String code) async {
    final userId = _requireUser();

    await _client
        .from('profiles')
        .update(<String, Object?>{'locale': code})
        .eq('id', userId);
  }

  /// Depose une photo de profil et la rattache au compte.
  ///
  /// UN NOM NEUF A CHAQUE DEPOT, jamais `avatar.jpg` ecrase. Une URL
  /// signee reste valable le temps de sa signature : en reutilisant le
  /// meme objet, un lien encore vivant montrerait la nouvelle photo. Un
  /// nom aleatoire rend l'ancien lien inoffensif, il pointe vers un
  /// objet supprime.
  ///
  /// L'ANCIENNE EST EFFACEE APRES, PAS AVANT. Si le depot echoue, le
  /// compte garde la photo qu'il avait ; l'inverse laisserait un profil
  /// sans visage sur un reseau qui a laché au mauvais moment.
  ///
  /// L'ISOLATION N'EST PAS ICI. La policy `avatars_insert` borne le depot
  /// au dossier `auth.uid()` : le chemin construit ci-dessous ne fait que
  /// designer, il n'autorise rien.
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async {
    final userId = _requireUser();
    final previous = (await current())?.avatarPath;

    final path = '$userId/${_uuid.v4()}.$extension';

    await _client.storage
        .from(_avatarBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: supabase.FileOptions(contentType: _mimeFor(extension)),
        );

    await _client
        .from('profiles')
        .update(<String, Object?>{'avatar_path': path})
        .eq('id', userId);

    if (previous != null && previous.isNotEmpty) {
      await _removeObject(previous);
    }

    return path;
  }

  /// Retire la photo de profil.
  Future<void> removeAvatar() async {
    final userId = _requireUser();
    final previous = (await current())?.avatarPath;

    // LA REFERENCE D'ABORD, LE FICHIER ENSUITE. Dans l'autre ordre, un
    // echec au milieu laisserait `avatar_path` pointer vers un objet
    // disparu, et chaque affichage partirait en erreur.
    await _client
        .from('profiles')
        .update(<String, Object?>{'avatar_path': null})
        .eq('id', userId);

    if (previous != null && previous.isNotEmpty) {
      await _removeObject(previous);
    }
  }

  /// URL temporaire pour afficher une photo.
  ///
  /// LE BUCKET EST PRIVE : il n'existe aucune URL permanente. Une heure
  /// suffit largement a un affichage, et un lien qui aurait fuite cesse de
  /// valoir tout seul.
  Future<String?> avatarUrl(String? path) async {
    if (path == null || path.isEmpty) return null;

    try {
      return await _client.storage
          .from(_avatarBucket)
          .createSignedUrl(path, 3600);
    } on Object {
      // Objet disparu, ou droit refuse : on affiche l'initiale plutot que
      // de casser l'ecran pour une image d'agrement.
      return null;
    }
  }

  /// Un echec de suppression ne doit pas defaire ce qui a reussi.
  ///
  /// Le fichier reste alors dans le bucket sans que rien n'y renvoie. Ce
  /// n'est pas une fuite, la policy le protege toujours, seulement de
  /// l'espace perdu, et c'est preferable a une erreur affichee apres un
  /// changement de photo qui, lui, a abouti.
  Future<void> _removeObject(String path) async {
    try {
      await _client.storage.from(_avatarBucket).remove(<String>[path]);
    } on Object {
      return;
    }
  }

  static const String _avatarBucket = 'avatars';

  static const Uuid _uuid = Uuid();

  /// Le bucket n'accepte que ces types : les envoyer explicitement evite
  /// que le SDK devine `application/octet-stream`, que Storage refuserait.
  static String _mimeFor(String extension) => switch (extension.toLowerCase()) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    'heic' => 'image/heic',
    _ => 'image/jpeg',
  };

  /// L'adresse de connexion ne se change pas ici.
  ///
  /// PASSE PAR AUTH, PAS PAR `profiles`. La colonne `email` de la table est
  /// un reflet tenu par le trigger `app.sync_profile_email` ; l'ecrire
  /// directement la ferait diverger de l'adresse qui authentifie
  /// reellement.
  ///
  /// Le parcours entier vit dans `AuthRepository.requestEmailChange` et
  /// `confirmEmailChange` : le SDK y est proscrit, il joint un defi PKCE
  /// que rien ne peut ensuite verifier. Voir ADR-017.

  /// Verifie le mot de passe actuel.
  ///
  /// RE-AUTHENTIFICATION AVANT UNE OPERATION SENSIBLE. Une session ouverte
  /// sur un telephone pose sur une table suffirait sinon a changer l'adresse
  /// de connexion, donc a prendre le compte.
  ///
  /// La verification passe par une connexion reelle avec l'adresse courante.
  /// Elle OUVRE DONC UNE NOUVELLE SESSION pour le meme utilisateur : les
  /// jetons sont remplaces, l'identite non. L'utilisateur reste connecte sur
  /// cet appareil, et c'est ce que la feuille lui annonce.
  ///
  /// Verifier sans ouvrir de session demanderait un point d'appel serveur
  /// dedie. C'est le prix a payer pour ne pas embarquer de secret dans le
  /// client.
  Future<bool> verifyPassword(String password) async {
    final email = _client.auth.currentUser?.email;
    if (email == null) return false;

    try {
      await _client.auth.signInWithPassword(email: email, password: password);
      return true;
    } on supabase.AuthException {
      return false;
    }
  }

  String _requireUser() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Aucune session : le profil ne peut pas être écrit.');
    }
    return userId;
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}

/// Les reglages d'exploitation de l'organisation.
///
/// PAS DANS `ProfileRepository`, et ce n'est pas un detail de rangement :
/// ceux-ci n'appartiennent a personne en particulier. Ils decident de la
/// facon dont TOUTE l'organisation travaille, et un seul role les change.
///
/// L'ISOLATION N'EST PAS ICI. `set_operational_settings` verifie
/// elle-meme que l'appelant est responsable actif de l'organisation
/// qu'elle modifie ; il n'y a aucun identifiant a passer, donc rien a
/// falsifier.
class OperationalSettingsRepository {
  const OperationalSettingsRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Enregistre les reglages. Un argument omis laisse la valeur en place.
  ///
  /// Retourne la valeur telle que le serveur l'a retenue : c'est lui qui
  /// borne, et c'est donc lui qui dit le resultat.
  Future<int> save({int? receivableDueDays}) async {
    final row =
        await _client.rpc<dynamic>(
              'set_operational_settings',
              params: <String, dynamic>{
                'p_receivable_due_days': receivableDueDays,
              },
            )
            as Map<String, dynamic>;

    return (row['receivable_due_days'] as num).toInt();
  }

  /// Change la devise de l'organisation (ADR-033). Le serveur refuse des
  /// qu'un montant est enregistre ; il retourne la devise retenue.
  Future<String> saveCurrency(String currency) async {
    final row =
        await _client.rpc<dynamic>(
              'set_organization_currency',
              params: <String, dynamic>{'p_currency': currency},
            )
            as Map<String, dynamic>;

    return row['currency'] as String;
  }

  /// Vrai des qu'un montant existe : la devise ne se change plus.
  Future<bool> currencyLocked() async =>
      await _client.rpc<dynamic>('organization_currency_locked') as bool;
}
