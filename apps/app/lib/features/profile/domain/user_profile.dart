import 'package:flutter/foundation.dart';

/// Le profil personnel d'un compte : ce que l'utilisateur peut changer de
/// lui-meme.
///
/// A NE PAS CONFONDRE AVEC `UserContext`. Celui-ci porte l'organisation, le
/// role et le perimetre ferme, des donnees resolues par le serveur, que le
/// client ne modifie jamais. Le profil, lui, est la seule ligne que
/// l'utilisateur a le droit de reecrire : `profiles_update` la borne a
/// `id = auth.uid()`.
///
/// L'ADRESSE DE CONNEXION N'EST PAS ICI. Elle vit dans Supabase Auth, pas
/// dans `profiles`, la colonne `email` de la table n'en est qu'un reflet,
/// tenu a jour par le trigger `app.sync_profile_email`. La changer passe
/// donc par Auth, jamais par un `update` sur cette table.
@immutable
class UserProfile {
  const UserProfile({
    required this.id,
    this.fullName,
    this.phone,
    this.avatarPath,
    this.locale = 'fr',
  });

  factory UserProfile.fromRow(Map<String, dynamic> row) => UserProfile(
    id: row['id'] as String,
    fullName: row['full_name'] as String?,
    phone: row['phone'] as String?,
    avatarPath: row['avatar_path'] as String?,
    locale: row['locale'] as String? ?? 'fr',
  );

  final String id;
  final String? fullName;
  final String? phone;

  /// Chemin Storage de la photo, jamais une URL.
  ///
  /// Aucun ecran ne l'affiche encore : deposer une photo demande un bucket
  /// dedie et un choix de dependance pour la selection d'image.
  ///
  /// Chemin de la photo dans le bucket `avatars`, ou `null`.
  ///
  /// PAS UNE URL. Le bucket est prive : il n'existe aucune adresse
  /// permanente, et l'application demande une URL signee d'une heure a
  /// chaque affichage. Stocker une URL la rendrait fausse au bout d'une
  /// heure, et lisible par quiconque la recopierait entre-temps.
  ///
  /// Le premier segment du chemin est l'identifiant du compte : c'est lui
  /// que les policies du bucket comparent.
  final String? avatarPath;

  /// Langue du compte, `fr` ou `en` (ADR-022). Elle fait foi sur la copie
  /// que l'appareil garde pour l'écran de connexion.
  final String locale;

  /// Prenom : le premier mot de `full_name`.
  ///
  /// La feuille d'edition saisit le prenom et le nom separement puis les
  /// joint, ce qui rend ce decoupage exact tant que le prenom tient en un
  /// mot. `profiles` ne porte qu'une colonne de nom.
  String? get firstName => _split()?.$1;

  /// Nom : ce qui suit le premier mot de `full_name`.
  String? get lastName => _split()?.$2;

  (String, String)? _split() {
    final name = fullName?.trim();
    if (name == null || name.isEmpty) return null;

    final cut = name.indexOf(' ');
    if (cut < 0) return (name, '');
    return (name.substring(0, cut), name.substring(cut + 1).trim());
  }

  /// Assemble un nom complet a partir des deux champs de saisie.
  static String joinName(String firstName, String lastName) => <String>[
    firstName.trim(),
    lastName.trim(),
  ].where((part) => part.isNotEmpty).join(' ');

  UserProfile copyWith({String? fullName, String? phone}) => UserProfile(
    id: id,
    fullName: fullName ?? this.fullName,
    phone: phone ?? this.phone,
    avatarPath: avatarPath,
    locale: locale,
  );

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.id == id &&
      other.fullName == fullName &&
      other.phone == phone &&
      other.avatarPath == avatarPath &&
      other.locale == locale;

  @override
  int get hashCode => Object.hash(id, fullName, phone, avatarPath, locale);
}
