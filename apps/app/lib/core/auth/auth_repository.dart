/// Authentification.
///
/// `CLAUDE.md` interdit tout systeme d'authentification parallele a
/// Supabase Auth. Cette interface ne cree pas un tel systeme : elle isole
/// l'application du SDK, ce qui permet de tester les ecrans et le routeur
/// sans reseau.
library;

/// Utilisateur authentifie, reduit a ce dont l'application a besoin.
class AuthUser {
  const AuthUser({required this.id, this.email, this.pendingEmail});

  final String id;
  final String? email;

  /// Adresse demandee, pas encore effective.
  ///
  /// Tant que le lien de confirmation n'est pas ouvert, [email] reste
  /// l'ancienne et c'est avec elle qu'on se connecte. GoTrue en exige meme
  /// DEUX quand « secure email change » est actif : une par boite.
  ///
  /// Sans ce champ, l'ecran ne pouvait pas dire a quelqu'un pourquoi sa
  /// nouvelle adresse ne fonctionne pas : il lui annonçait un changement
  /// fait, alors qu'il etait a moitie fait.
  final String? pendingEmail;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is AuthUser && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

/// Issue d'une tentative de connexion.
sealed class SignInResult {
  const SignInResult();
}

class SignInSucceeded extends SignInResult {
  const SignInSucceeded(this.user);

  final AuthUser user;
}

/// Identifiants refuses.
///
/// Le message ne distingue jamais « adresse inconnue » de « mot de passe
/// incorrect » : cela renseignerait un attaquant sur les comptes
/// existants.
class SignInRejected extends SignInResult {
  const SignInRejected();
}

/// Serveur injoignable. L'utilisateur peut reessayer.
class SignInUnavailable extends SignInResult {
  const SignInUnavailable(this.reason);

  final String reason;
}

/// Erreur inattendue.
class SignInFailed extends SignInResult {
  const SignInFailed(this.reason);

  final String reason;
}

/// Issue d'une demande de reinitialisation de mot de passe.
///
/// DEUX CAS SEULEMENT, et c'est deliberé : « la demande est partie » ou
/// « le serveur est injoignable ».
///
/// Il n'existe PAS de cas « adresse inconnue ». Repondre cela transformerait
/// l'ecran en annuaire : on saisit une adresse, et la reponse dit si le
/// compte existe. Meme raison que [SignInRejected], qui ne distingue jamais
/// l'adresse inconnue du mot de passe faux.
sealed class PasswordResetResult {
  const PasswordResetResult();
}

/// La demande a ete transmise.
///
/// Ne signifie PAS qu'un courriel a ete envoye : si l'adresse n'existe pas,
/// rien ne part. L'utilisateur voit le meme message dans les deux cas.
class PasswordResetRequested extends PasswordResetResult {
  const PasswordResetRequested();
}

/// Serveur injoignable, ou quota d'envoi atteint.
class PasswordResetUnavailable extends PasswordResetResult {
  const PasswordResetUnavailable(this.reason);

  final String reason;
}

/// Issue d'un changement de mot de passe par jeton de courriel.
sealed class PasswordChangeResult {
  const PasswordChangeResult();
}

/// Le mot de passe est change, et toutes les sessions du compte fermees.
class PasswordChanged extends PasswordChangeResult {
  const PasswordChanged();
}

/// Jeton expire, deja consomme, ou inexistant.
///
/// Les trois se reparent de la meme facon -- redemander un courriel -- et
/// les distinguer renseignerait qui essaie des jetons.
class PasswordChangeTokenRefused extends PasswordChangeResult {
  const PasswordChangeTokenRefused();
}

/// Mot de passe refuse par la politique du projet.
class PasswordChangeRejected extends PasswordChangeResult {
  const PasswordChangeRejected(this.reason);

  final String reason;
}

/// Serveur injoignable ou en echec. Reessayer a du sens.
class PasswordChangeUnavailable extends PasswordChangeResult {
  const PasswordChangeUnavailable(this.reason);

  final String reason;
}

/// Issue d'une demande de changement d'adresse de connexion.
sealed class EmailChangeRequestResult {
  const EmailChangeRequestResult();
}

/// La demande est enregistree, le courriel demande a GoTrue.
///
/// L'adresse N'A PAS CHANGE. [pendingEmail] est celle qui attend sa
/// confirmation ; la connexion se fait toujours avec l'ancienne.
class EmailChangeRequested extends EmailChangeRequestResult {
  const EmailChangeRequested(this.pendingEmail);

  final String pendingEmail;
}

/// Mot de passe actuel refuse.
///
/// Le seul refus que l'utilisateur corrige en retapant.
class EmailChangePasswordRefused extends EmailChangeRequestResult {
  const EmailChangePasswordRefused();
}

/// L'adresse demandee ne convient pas : invalide, deja prise, ou identique.
class EmailChangeAddressRefused extends EmailChangeRequestResult {
  const EmailChangeAddressRefused(this.reason);

  final String reason;
}

/// Serveur injoignable, quota d'envoi atteint, ou echec inattendu.
class EmailChangeRequestUnavailable extends EmailChangeRequestResult {
  const EmailChangeRequestUnavailable(this.reason);

  final String reason;
}

/// Issue d'une confirmation de changement d'adresse.
sealed class EmailChangeConfirmResult {
  const EmailChangeConfirmResult();
}

/// L'adresse de connexion du compte est desormais [email].
class EmailChangeConfirmed extends EmailChangeConfirmResult {
  const EmailChangeConfirmed(this.email);

  /// L'adresse effective apres bascule. Nulle si GoTrue ne l'a pas rendue.
  final String? email;
}

/// Une confirmation sur deux.
///
/// « Secure email change » exige un lien par boite. Celui-ci est valide, il
/// en reste un dans l'autre boite. Sans ce cas distinct, l'ecran annoncerait
/// un changement fait alors qu'il est a moitie fait.
class EmailChangeAwaitingOther extends EmailChangeConfirmResult {
  const EmailChangeAwaitingOther();
}

/// Jeton expire, deja consomme, ou inexistant.
class EmailChangeTokenRefused extends EmailChangeConfirmResult {
  const EmailChangeTokenRefused();
}

/// Serveur injoignable ou en echec. Reessayer a du sens.
class EmailChangeConfirmUnavailable extends EmailChangeConfirmResult {
  const EmailChangeConfirmUnavailable(this.reason);

  final String reason;
}

abstract interface class AuthRepository {
  /// Utilisateur courant, ou `null`.
  AuthUser? get currentUser;

  /// Changements de session : connexion, deconnexion, expiration du jeton.
  Stream<AuthUser?> get userChanges;

  /// Emet quand une session vient d'etre ouverte par un lien de
  /// reinitialisation.
  ///
  /// Une telle session ressemble a toutes les autres : rien dans
  /// [userChanges] ne la distingue. Sans ce signal, le porteur du lien est
  /// mene a son accueil comme un utilisateur ordinaire -- et il y est
  /// coince, puisque changer son mot de passe depuis son compte exige
  /// l'ancien, celui qu'il ne connait plus.
  Stream<void> get passwordRecoveries;

  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  });

  /// Envoie un lien de reinitialisation a cette adresse.
  ///
  /// Le lien authentifie temporairement son porteur, qui peut alors definir
  /// un nouveau mot de passe via [updatePassword]. Le mot de passe actuel
  /// n'est jamais demande -- c'est justement celui qui est oublie.
  Future<PasswordResetResult> requestPasswordReset(String email);

  /// Change le mot de passe a partir du jeton recu par courriel.
  ///
  /// N'OUVRE AUCUNE SESSION. Le jeton part vers l'Edge Function
  /// `reset-password`, qui le verifie et ecrit le mot de passe cote
  /// serveur, puis ferme toutes les sessions du compte. Le navigateur ne
  /// recoit jamais de jeton d'acces. Voir ADR-014.
  Future<PasswordChangeResult> changePasswordWithToken({
    required String tokenHash,
    required String password,
  });

  /// Definit un nouveau mot de passe pour la session en cours.
  ///
  /// Suppose une session ouverte : soit l'utilisateur est connecte, soit il
  /// arrive d'un lien de reinitialisation, qui en ouvre une.
  ///
  /// [currentPassword] EST EXIGE DU COMPTE QUI EN A DEJA UN. GoTrue refuse
  /// l'ecriture sans lui -- « Current password required when setting new
  /// password » -- des que
  /// `GOTRUE_SECURITY_UPDATE_PASSWORD_REQUIRE_CURRENT_PASSWORD` est actif,
  /// et il l'est sur le projet heberge. Le verifier cote client ne dispense
  /// pas de le transmettre : le serveur le reclame dans le meme appel.
  ///
  /// Il reste nul sur les deux chemins ou il n'existe pas. La session ouverte
  /// par un lien de reinitialisation : GoTrue dispense du controle. Et
  /// l'invitation : le compte n'a pas encore de mot de passe, il n'y a donc
  /// rien a confirmer.
  Future<void> updatePassword(String password, {String? currentPassword});

  /// Demande le changement de l'adresse de connexion.
  ///
  /// N'OUVRE ET NE REMPLACE AUCUNE SESSION. La demande part vers l'Edge
  /// Function `request-email-change`, qui verifie [currentPassword] cote
  /// serveur puis demande le changement a GoTrue SANS defi PKCE. Le jeton
  /// range est donc un condensat nu, que [confirmEmailChange] peut
  /// verifier depuis n'importe quel appareil. Voir ADR-017.
  ///
  /// L'ADRESSE NE CHANGE PAS ICI. Un courriel part vers la nouvelle boite ;
  /// tant que son lien n'est pas ouvert, la connexion se fait avec
  /// l'ancienne. C'est ce qui empeche de se verrouiller dehors avec une
  /// faute de frappe.
  Future<EmailChangeRequestResult> requestEmailChange({
    required String email,
    required String currentPassword,
  });

  /// Confirme le changement a partir du jeton recu par courriel.
  ///
  /// N'OUVRE AUCUNE SESSION. Le jeton part vers l'Edge Function
  /// `confirm-email-change`, qui le verifie cote serveur ; la session que
  /// la verification produit y reste et y est revoquee. Le navigateur ne
  /// recoit jamais de jeton d'acces.
  ///
  /// L'utilisateur reste connecte la ou il l'etait : ce n'est pas une
  /// reprise en main, c'est un changement d'adresse.
  Future<EmailChangeConfirmResult> confirmEmailChange(String tokenHash);

  /// Ferme toutes les sessions SAUF celle-ci.
  ///
  /// C'EST LE GESTE D'UN COMPTE COMPROMIS. Se deconnecter ne ferme que
  /// l'appareil courant -- c'est le defaut de GoTrue, et il est juste :
  /// quitter l'application sur son telephone ne doit pas deconnecter son
  /// collegue. Mais quelqu'un dont le mot de passe a fuite n'avait alors
  /// aucun moyen d'expulser l'intrus. Un audit l'a releve (AUTH-1).
  ///
  /// UN SEUL APPELANT : le changement de mot de passe, qui la declenche
  /// sans la demander. C'est le seul chemin qui expulse un intrus, et il
  /// est le bon -- laisser l'intrus dehors sans changer le mot de passe
  /// qu'il connait ne le tiendrait qu'une minute.
  ///
  /// `others` PLUTOT QUE `global` : l'utilisateur reste connecte la ou il
  /// vient d'agir. Le deconnecter lui aussi transformerait une mesure de
  /// securite en punition, et il hesiterait a s'en servir.
  Future<void> signOutOtherSessions();

  Future<void> signOut();
}
