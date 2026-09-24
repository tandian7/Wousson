# ADR-031 : Pas d'organisation de démonstration

**Statut** : acceptée
**Date** : 2026-09-24
**Remplace** : [ADR-025](ADR-025-organisation-de-demonstration.md)
**Liée à** : [ADR-002](ADR-002-multi-tenancy-rls.md), [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

L'ADR-025 ouvrait en lecture une organisation fictive à tout compte
authentifié, remplie chaque nuit par `pg_cron`. Elle a été poussée en
production le 2026-09-24, avant la publication de l'application qui savait
la tenir à part.

Pendant cet écart, l'application en ligne a listé « Ferme de Kindia »
parmi les fermes de chaque client. Rien n'a été écrit ni exposé d'un client
à l'autre, mais le défaut montre le prix de la construction : une policy qui
s'ouvre à tous oblige chaque lecture du client à se borner elle-même, et le
moindre oubli mêle la démo aux données réelles.

Le produit n'en a pas besoin aujourd'hui.

## Décision

**Il n'y a pas d'organisation de démonstration.** Aucune policy ne s'ouvre
à tous les comptes authentifiés sur une table d'exploitation.

Le retrait se fait en deux temps, pour que l'application déjà publiée ne
casse jamais :

1. `retrait_de_la_demonstration` : la tâche de nuit, les policies de
   lecture, les données, les deux comptes fictifs, les gardes, les
   fonctions, et `pg_cron` s'il ne sert plus. Elle n'efface que sous les
   identifiants constants de la démo, et seulement si l'organisation porte
   la marque. L'application sort le mode démonstration dans la même
   livraison.
2. Une fois cette application publiée, une migration retire la colonne
   `organizations.is_demo` et rend à `platform_organizations` sa définition
   sans filtre. L'application de l'ADR-025 lit encore la colonne : la
   retirer plus tôt ferait échouer sa requête.

## Conséquences

* Un nouvel inscrit ouvre une application vide, comme avant l'ADR-025.
* Les filtres `organization_id` ajoutés côté client aux fermes et aux
  causes de mortalité restent : ils ne protègent rien, RLS le fait, mais
  ils bornent la liste à l'organisation courante.
* Si une démonstration revient, elle se décide par un nouvel ADR, qui devra
  dire comment elle se tient à l'écart des données réelles sans compter
  sur la discipline de chaque requête du client.
