/// Roles et statuts, refletant exactement le modele PostgreSQL.
///
/// Les valeurs `wireName` correspondent aux types `public.org_role` et
/// `public.member_status`. Toute divergence casserait la lecture des
/// donnees renvoyees par l'API.
///
/// Voir `docs/roles-access.md`.
library;

/// Role d'un membre au sein d'une organisation cliente.
///
/// `platform_admin` n'y figure pas, et c'est deliberé : le type
/// PostgreSQL `org_role` ne le contient pas non plus. Un utilisateur
/// client ne peut donc pas recevoir ce role, ni en base ni ici. La
/// separation plateforme / client de `docs/roles-access.md` est portee par
/// le type lui-meme, pas par une regle qu'on pourrait oublier d'ecrire.
///
/// L'appartenance a l'equipe Wousson est un fait distinct, porte par
/// `AccessScope.isPlatformAdmin`.
enum OrgRole {
  /// Responsable ferme. Comprend la performance et decide.
  farmManager('farm_manager'),

  /// Gestionnaire ferme. Fait tourner la ferme : il produit la donnee de
  /// base, collecte, mortalite, sortie d'aliment, et tient les stocks
  /// et les comptes.
  farmOperator('farm_operator');

  const OrgRole(this.wireName);

  /// Valeur telle que stockee dans PostgreSQL et transmise par l'API.
  final String wireName;

  /// Lit un role depuis l'API.
  ///
  /// Retourne `null` sur une valeur inconnue plutot que de deviner : un
  /// role non reconnu doit se traduire par une absence de droits, jamais
  /// par un repli permissif. C'est ce que recoit un `field_agent`, role
  /// retire par l'ADR-020 : la valeur survit dans le type PostgreSQL pour
  /// le journal d'audit, elle n'ouvre plus rien.
  static OrgRole? tryParse(String? value) {
    if (value == null) return null;
    for (final role in OrgRole.values) {
      if (role.wireName == value) return role;
    }
    return null;
  }

  /// Ce role exige-t-il un rattachement a une ferme ?
  ///
  /// LE GESTIONNAIRE TRAVAILLE DANS UNE FERME. Son perimetre EST une ferme :
  /// sans rattachement, `app.current_user_farm_ids()` rend une liste vide,
  /// RLS ne lui accorde aucune ligne, et il ouvre un produit vide sans
  /// savoir pourquoi.
  ///
  /// LE RESPONSABLE, LUI, EST AU NIVEAU DE L'ORGANISATION. Il arbitre entre
  /// ses fermes, en ouvre, y affecte ses equipes, l'enfermer dans une
  /// seule lui retirerait ce qui fait son role.
  ///
  /// C'est une regle de PRODUIT, ecrite ici une fois. L'interface s'en sert
  /// pour exiger le choix d'une ferme a l'invitation. Elle ne remplace pas
  /// la verification serveur, qui reste celle de PostgreSQL.
  bool get needsFarm => this != OrgRole.farmManager;
}

/// Statut d'un membre dans une organisation.
///
/// Seul [MemberStatus.active] ouvre un acces. C'est la meme regle que
/// celle appliquee par `app.current_user_org_ids()` cote PostgreSQL :
/// un membre invite, suspendu ou desactive n'obtient rien.
enum MemberStatus {
  /// Invitation envoyee, pas encore acceptee.
  invited('invited'),

  /// Compte actif.
  active('active'),

  /// Acces suspendu temporairement.
  suspended('suspended'),

  /// Compte desactive. La ligne reste, pour que l'historique demeure
  /// attribuable.
  disabled('disabled');

  const MemberStatus(this.wireName);

  final String wireName;

  /// Vrai uniquement pour [MemberStatus.active].
  bool get grantsAccess => this == MemberStatus.active;

  /// Lit un statut depuis l'API.
  ///
  /// Une valeur inconnue donne `null`, ce qui revient a refuser l'acces.
  static MemberStatus? tryParse(String? value) {
    if (value == null) return null;
    for (final status in MemberStatus.values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// Bloc de gestes attribue par le responsable (ADR-027).
///
/// Le role dit qui decide ; les blocs disent qui fait quoi. Un bloc
/// s'attribue en entier : les permissions qu'il ouvre sont fixees dans
/// `PermissionMatrix`, une fois.
enum MemberDuty {
  /// Collecte et cheptel.
  collection('collection'),

  /// Aliment et stocks.
  inventory('inventory'),

  /// Ventes et encaissements.
  sales('sales'),

  /// Depenses.
  expenses('expenses');

  const MemberDuty(this.wireName);

  /// Valeur du type PostgreSQL `member_duty`.
  final String wireName;

  /// Une valeur inconnue donne `null` : un bloc qu'on ne sait pas lire
  /// n'ouvre rien.
  static MemberDuty? tryParse(String? value) {
    for (final duty in MemberDuty.values) {
      if (duty.wireName == value) return duty;
    }
    return null;
  }

  /// Lit une liste venue de l'API, en ecartant ce qu'on ne connait pas.
  static Set<MemberDuty> parseAll(Object? values) => <MemberDuty>{
    if (values is List)
      for (final value in values) ?tryParse(value?.toString()),
  };
}
