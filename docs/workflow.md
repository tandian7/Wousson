# Tests, CI/CD, versions et observabilité

## Tests

**Unit** : calculs, règles métier, permissions, validation, lecture des lignes PostgREST.

**Widget** : les composants Flutter importants.

**Integration** : les parcours critiques.

```
connexion
création ferme
mise en place du cheptel
saisie de la collecte
déclaration de mortalité
suivi par période
facturation
```

**RLS** : tester explicitement l'isolation entre organisations (voir `database.md`).

**Web** : Playwright lorsque pertinent.

Les calculs métier sont testés avec des cas réels : effectif reconstruit depuis les événements, taux de ponte par jour, semaine, mois et année, déduction automatique d'aliment, coût par alvéole, marge nette.

## CI/CD

Chaque pull request déclenche :

```
format
lint
static analysis
unit tests
integration tests lorsque pertinent
build
```

Aucune fonctionnalité importante ne peut être fusionnée si les tests échouent. Aucun secret n'est commité.

## Git

`main` est la branche de production.

```
feature/production-collection
feature/inventory-alerts
feature/subscription

fix/collection-duplicate
fix/stock-calculation
```

Pas de branches permanentes `web`, `android` ou `ios`. Les trois plateformes se construisent depuis la même base de code Flutter.

## Versions

Une version unique `MAJOR.MINOR.PATCH`, par exemple `1.4.0`, visible dans Flutter Web, Android, iOS, les logs et Sentry. Une fonctionnalité est testée sur les plateformes concernées avant release.

Elle est déclarée dans `apps/app/pubspec.yaml`. `apps/web/package.json` suit
la même numérotation ; `supabase/tests/package.json` ne la suit pas — c'est
un outil de développement, pas un livrable.

En `0.x`, une rupture de modèle incrémentait le MINOR : le produit n'avait
ni client ni donnée à migrer, et monter en `1.0` aurait donné un signal faux
sur la maturité. **Cette règle s'arrête à la `1.0.0`** — dès qu'une donnée
appartient à quelqu'un, une rupture se signale par le MAJOR et se
documente.

| Version | Ce qu'elle porte |
| --- | --- |
| `0.1.0` | socle : multi-tenant, RLS, permissions, navigation par rôle |
| `0.2.0` | retrait de l'offline (ADR-008), la ferme porte le cheptel (ADR-009), suivi par période (ADR-010) |
| `1.0.0` | première mise en production : pièces numérotées, fenêtre de saisie, déploiement Cloudflare (ADR-013) |

## Feature flags

Les fonctionnalités expérimentales passent par des flags, pas par des forks de code.

```
advanced_finance
new_dashboard
mobile_money
multi_currency
```

Le code peut être déployé sans activer la fonctionnalité pour tous les clients.

## Sécurité

* Aucune clé secrète dans Flutter.
* Aucune clé service Supabase dans le frontend. La `service_role key` n'est jamais embarquée dans l'application.
* RLS obligatoire.
* Validation et contrôle des permissions côté serveur.
* Rate limiting lorsque nécessaire.
* Logs des opérations sensibles.
* Webhooks protégés.
* Chiffrement en transit, gestion sécurisée des secrets.
* Sauvegardes automatiques quotidiennes.

## Observabilité

Sentry dans Flutter, Web et Edge Functions lorsque pertinent. Contexte utile à chaque erreur : organisation, utilisateur, version, plateforme, opération. Aucune donnée personnelle ou financière inutile dans les logs.

## Product analytics

PostHog pour l'usage produit.

```
farm_created
livestock_placed
production_recorded
mortality_recorded
inventory_updated
insights_period_changed
report_viewed
subscription_started
subscription_cancelled
```

Aucune donnée sensible envoyée comme événement analytics.
