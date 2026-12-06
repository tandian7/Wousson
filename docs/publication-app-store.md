# Publier Wousson sur l’App Store

Ce que demande Apple, ce que le dépôt fournit déjà, et ce qui reste à faire
avant le premier envoi. Le tronc commun avec Google Play est dans
[deploiement.md, section 7 bis](deploiement.md#7-bis-publier-sur-google-play-et-lapp-store).

État au 15 novembre 2026 : **rien n’est encore soumis.** Le code satisfait
les deux exigences d’Apple qui refusent le plus souvent une application
(suppression du compte, aucun paiement in-app). Il manque le compte
développeur, un Mac et trois réglages du projet Xcode.

## 1. Ce que le dépôt fournit déjà

| Élément | Valeur | Où |
| --- | --- | --- |
| Identifiant (bundle ID) | `com.wousson.wousson` | `ios/Runner.xcodeproj/project.pbxproj` |
| Nom affiché | Wousson | `ios/Runner/Info.plist` |
| Version | `1.0.0+3` ; le nombre après `+` augmente à chaque envoi | `apps/app/pubspec.yaml` |
| iOS minimal | 13.0 | `project.pbxproj` |
| Appareils | iPhone **et iPad** (`TARGETED_DEVICE_FAMILY = "1,2"`) | `project.pbxproj` |
| Icônes | jeu complet, dont le 1024 × 1024 | `ios/Runner/Assets.xcassets/AppIcon.appiconset` |
| Accès aux photos | justifié (photo de profil seulement) | `NSPhotoLibraryUsageDescription` |
| Suppression du compte | Paramètres, Sécurité, « Supprimer mon compte » (ADR-039) | application |
| Paiement | masqué hors Web (ADR-038) | écran Abonnement |
| Confidentialité | `https://wousson.com/informations-legales/confidentialite` | site public |
| Conditions générales | `https://wousson.com/informations-legales/conditions-generales` | site public |
| Suppression expliquée | `https://wousson.com/informations-legales/suppression-de-compte` | site public |
| Support | `https://wousson.com/contact` | site public |

L’authentification est par courriel et mot de passe seulement. Sans
connexion Google ou Facebook, Apple n’exige pas « Se connecter avec Apple »
(règle 4.8).

## 2. Ce qui reste à faire dans le code

Trois réglages, à faire sur une branche et à vérifier par un build
TestFlight avant la soumission.

### 2.1 Déclarer le chiffrement

Sans cette clé, App Store Connect pose la question du chiffrement à chaque
build, et le build reste bloqué tant qu’on n’y a pas répondu. Wousson
n’utilise que le HTTPS du système, ce qui l’exempte :

```xml
<!-- ios/Runner/Info.plist -->
<key>ITSAppUsesNonExemptEncryption</key>
<false/>
```

### 2.2 Ajouter le manifeste de confidentialité

Apple refuse un envoi qui utilise certaines API « à raison déclarée » sans
`PrivacyInfo.xcprivacy`. `shared_preferences` repose sur `UserDefaults`, qui
en fait partie. Les plugins récents apportent leur propre manifeste ;
l’application doit aussi avoir le sien, ajouté à la cible Runner dans Xcode :

* `NSPrivacyTracking` : `false` (aucun suivi publicitaire) ;
* `NSPrivacyAccessedAPITypes` : `NSPrivacyAccessedAPICategoryUserDefaults`,
  raison `CA92.1` (préférences propres à l’application : la langue de
  l’écran de connexion, ADR-022) ;
* `NSPrivacyCollectedDataTypes` : les mêmes données que la section 4.3
  ci-dessous.

Apple envoie par courriel, après l’envoi, la liste des API qu’il a trouvées
sans déclaration. On complète le manifeste à partir de cette liste.

### 2.3 Trancher la question de l’iPad

Le projet déclare l’iPad. Il faut alors des captures iPad, et le relecteur
essaiera l’application sur un iPad. Le shell responsive le permet (ADR-007),
mais il faut le vérifier sur un vrai écran 13 pouces avant la soumission.

* **Garder l’iPad** : captures 13 pouces obligatoires, essai sur simulateur
  iPad.
* **iPhone seul** : `TARGETED_DEVICE_FAMILY = "1"`. On ne pourra plus
  rajouter l’iPad sans une nouvelle relecture.

*Recommandation* : garder l’iPad. Un responsable de ferme lira ses
indicateurs sur tablette, et le travail est déjà fait côté Flutter.

### 2.4 À vérifier : aucun prix affiché sur iOS

La règle 3.1.1 interdit tout appel à payer hors de l’App Store. Wousson
relève de la règle 3.1.3(b) : un service multiplateforme dont l’abonnement
se règle ailleurs. C’est permis, à condition qu’**aucun bouton, lien ni
prix** n’incite à payer depuis l’application. L’écran Abonnement masque déjà
le paiement hors Web. Il reste à vérifier que la chaîne
`billPerMonthExclTax` (22 € HT par mois) ne s’affiche pas sur iOS. Si elle
s’affiche, la masquer comme le bouton.

## 3. Ce qu’il faut avoir avant de commencer

### 3.1 Un compte Apple Developer Program

99 USD par an, à souscrire sur `developer.apple.com/programs`.

| Type | Ce qu’il demande | Nom affiché sous l’application |
| --- | --- | --- |
| **Organisation** | entreprise immatriculée et numéro **D-U-N-S** (gratuit, Dun & Bradstreet, une à deux semaines), site Web au nom de l’entreprise, adresse de courriel sur ce domaine | le nom de l’entreprise |
| **Individuel** | une pièce d’identité | le nom et le prénom du titulaire |

**Le compte individuel débloque tout de suite.** Il ne demande pas
d’entreprise. Son seul défaut : l’App Store affiche « Lansana Cisse » comme
vendeur au lieu de Wousson. On peut ensuite **migrer** le compte vers une
organisation, sans republier l’application ni perdre ses avis. Pour un
produit B2B vendu à des entreprises, l’organisation inspire davantage
confiance. C’est une question d’image, pas une contrainte technique.

### 3.2 Un Mac

Xcode ne tourne que sur macOS. Trois possibilités :

| Option | Coût | Remarque |
| --- | --- | --- |
| Un Mac à soi (un Mac mini M2 d’occasion suffit) | à partir d’environ 400 € | le plus simple dans la durée ; les certificats restent sur la machine |
| Mac loué à distance (MacinCloud, MacStadium…) | environ 30 € par mois | les certificats vivent sur une machine tierce |
| Service de build (Codemagic, Bitrise) | offre gratuite limitée | les certificats et `SUPABASE_PUBLISHABLE_KEY` y sont déposés ; jamais sur GitHub (voir la règle des secrets) |

Xcode doit être assez récent pour le SDK exigé par Apple au moment de
l’envoi. Apple relève ce minimum chaque printemps.

### 3.3 Un compte d’essai pour le relecteur

Apple ne s’inscrit pas lui-même. Il lui faut :

* un responsable sur une organisation de test, **jamais** Tandian Badiar
  Farm ;
* des données sur plusieurs mois (cheptel, collectes, dépenses, ventes),
  pour que les indicateurs aient quelque chose à montrer ;
* un abonnement qui ne bloque pas pendant la relecture (essai ou absence de
  ligne `subscriptions`) ;
* son courriel et son mot de passe dans « App Review Information ».

## 4. App Store Connect : la fiche

### 4.1 Créer l’application

App Store Connect, Apps, « + ». Plateforme iOS, nom **Wousson**, langue
principale **français**, bundle ID `com.wousson.wousson` (à déclarer d’abord
dans Certificates, Identifiers & Profiles), SKU libre (`wousson-ios`).

Le nom doit être libre sur l’App Store. Le vérifier dès que le compte
existe.

### 4.2 Les textes, en français et en anglais (ADR-022)

| Champ | Limite | Remarque |
| --- | --- | --- |
| Nom | 30 caractères | Wousson |
| Sous-titre | 30 caractères | par exemple « Gestion de ferme avicole » |
| Description | 4000 caractères | reprendre le site ; ni géographie ni règle de calcul, comme sur le site |
| Mots-clés | 100 caractères | pondeuses, ponte, aviculture, ferme, œufs, cheptel… |
| Texte promotionnel | 170 caractères | modifiable sans nouvelle relecture |
| URL d’assistance | obligatoire | `https://wousson.com/contact` |
| URL marketing | facultative | `https://wousson.com` |
| Politique de confidentialité | obligatoire | `https://wousson.com/informations-legales/confidentialite` |
| Catégorie | | principale **Économie et entreprise** ; secondaire **Productivité** |
| Copyright | | `2026 Xxxxx` (titulaire du compte) |

### 4.3 Confidentialité de l’application (« étiquette nutritionnelle »)

Déclarer ce que Wousson collecte, **lié à l’identité**, **sans suivi** :

| Catégorie Apple | Donnée Wousson | Usage |
| --- | --- | --- |
| Coordonnées : nom, adresse e-mail | compte, membres de l’équipe | fonctionnement de l’application |
| Photos | photo de profil | fonctionnement de l’application |
| Contenu utilisateur : autre | saisies de ferme, justificatifs | fonctionnement de l’application |
| Informations financières : autres | dépenses, ventes, créances de la ferme | fonctionnement de l’application |
| Identifiants : identifiant utilisateur | UUID Supabase | fonctionnement de l’application |

Aucune publicité, aucun suivi, aucune analyse tierce. Si un outil
d’observabilité (Sentry…) est ajouté un jour, cette fiche et le manifeste
changent avec lui.

### 4.4 Classification par âge

Répondre « non » partout : 4+.

### 4.5 Les captures

| Taille | Pixels (portrait) | Obligatoire |
| --- | --- | --- |
| iPhone 6,9 pouces | 1320 × 2868 | oui |
| iPad 13 pouces | 2064 × 2752 | oui, si l’iPad est gardé |

De trois à dix captures par taille et par langue. Les prendre sur le
simulateur avec le compte d’essai : accueil du responsable, Ponte, Cheptel,
Argent, bilan mensuel. Aucune donnée réelle de client à l’écran.

### 4.6 Prix et disponibilité

**Gratuit.** L’abonnement se règle sur le Web (ADR-038). Disponibilité :
tous les pays (marché mondial).

## 5. Construire et envoyer

Sur le Mac, depuis `apps/app` :

```bash
flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```

Avant le premier build, ouvrir `ios/Runner.xcworkspace` dans Xcode, cible
Runner, Signing & Capabilities : cocher « Automatically manage signing » et
choisir l’équipe. Xcode crée le certificat et le profil. **Ne pas commiter**
le `DEVELOPMENT_TEAM` qu’il écrit dans `project.pbxproj` sans l’avoir
décidé : c’est un identifiant, pas un secret, mais il lie le dépôt à un
compte.

Le build produit `build/ios/ipa/*.ipa`. L’envoyer par l’application
**Transporter** (gratuite, Mac App Store), ou par Xcode, Organizer,
Distribute App.

`no_server_secrets_test.dart` protège l’APK et le Web. Il protège aussi
l’IPA, à condition de ne passer que les deux variables publiques ci-dessus.

## 6. TestFlight, puis la relecture

1. Le build apparaît dans TestFlight après 10 à 30 minutes de traitement.
2. **Test interne** (jusqu’à 100 membres de l’équipe App Store Connect) :
   aucune relecture, disponible tout de suite. Essayer sur un vrai iPhone :
   connexion, inscription, collecte, suppression de compte, mode avion.
3. **Test externe** (jusqu’à 10 000 testeurs, par lien public) : une
   relecture légère, d’environ un jour. Utile pour les éleveurs pilotes.
4. Soumettre à la relecture App Store. Compter de 24 à 48 heures en général.
   Choisir une publication **manuelle**, pour ouvrir le jour voulu.

### Ce que le relecteur va essayer, et ce qu’il doit trouver

| Il essaie | Il doit voir |
| --- | --- |
| Se connecter avec le compte d’essai | l’accueil et des données |
| S’inscrire | un compte en essai de quatorze jours (ADR-023) |
| Chercher comment payer | aucun bouton, aucun lien, aucun prix |
| Supprimer le compte | le geste dans Paramètres, Sécurité |
| Couper le réseau | un message qui dit que l’enregistrement a échoué, jamais un faux succès |
| Ouvrir les liens d’aide | des pages qui existent (`public_site_parity_test.dart`) |

Note pour le relecteur, dans « App Review Information » : préciser que
Wousson est un service B2B multiplateforme, que l’abonnement se souscrit
sur le site Web par le responsable de l’exploitation (règle 3.1.3(b)), et
qu’une connexion Internet est nécessaire.

## 7. Après la publication

* Chaque mise à jour : augmenter le nombre après `+` dans `pubspec.yaml`,
  reconstruire, envoyer, soumettre.
* Le certificat de distribution expire au bout d’un an ; Xcode le renouvelle
  s’il gère la signature.
* L’abonnement Apple Developer se renouvelle chaque année. S’il expire,
  l’application disparaît de l’App Store.

## Récapitulatif : dans l’ordre

1. Souscrire le compte Apple Developer : individuel tout de suite, ou
   organisation une fois l’entreprise immatriculée et le D-U-N-S obtenu.
2. Trouver un Mac.
3. Sur une branche : `ITSAppUsesNonExemptEncryption`, `PrivacyInfo.xcprivacy`,
   décision sur l’iPad, vérification qu’aucun prix ne s’affiche sur iOS.
4. Préparer l’organisation et le compte d’essai du relecteur.
5. Créer la fiche App Store Connect : textes FR et EN, confidentialité,
   captures.
6. Construire, envoyer, essayer en TestFlight interne.
7. Soumettre.
