# Docs de domaine

Comment les skills d'ingénierie doivent lire la documentation de domaine de ce
dépôt avant d'explorer le code.

## À lire avant d'explorer

- **`CLAUDE.md`** à la racine : il fait autorité. Ordre de priorité, interdits
  absolus, les 9 questions, règles métier fondatrices.
- **`CONTEXT.md`** à la racine, s'il existe : le glossaire du domaine.
- **`docs/architecture/`** : les ADR. Lire celles qui touchent la zone où l'on
  s'apprête à travailler.
- **`docs/`** : `architecture.md`, `roles-access.md`, `database.md`,
  `indicateurs.md`, `finance-billing.md`, `design-system.md`, `workflow.md`.
  Le tableau « Documentation détaillée » de `CLAUDE.md` dit lequel couvre quoi.

**`docs/sources/` ne fait pas autorité.** Ce sont les documents d'origine,
antérieurs au changement de nom. En cas d'écart, les fichiers ci-dessus
l'emportent.

Si `CONTEXT.md` n'existe pas, **poursuivre en silence**. Ne pas signaler son
absence, ne pas proposer de le créer d'emblée. `/domain-modeling` (atteint par
`/grill-with-docs` et `/improve-codebase-architecture`) le crée au moment où un
terme se fixe réellement.

## Où vivent les ADR

**`docs/architecture/`, pas `docs/adr/`.** Ce dépôt tenait déjà vingt ADR quand
ces skills ont été installés ; elles n'ont pas été déplacées.

Nommage : `ADR-<NNN>-<titre-en-tirets>.md`, numérotation continue depuis 001.
`docs/architecture/README.md` les liste.

```
/
├── CLAUDE.md
├── CONTEXT.md              ← créé à la demande, pas encore là
├── docs/
│   ├── architecture/       ← les ADR
│   │   ├── ADR-001-monorepo.md
│   │   └── … jusqu'à ADR-021
│   ├── architecture.md
│   └── …
├── apps/app/               Flutter
├── apps/web/               Next.js
└── supabase/               PostgreSQL, RLS, Edge Functions
```

Dépôt à contexte unique : un seul `CONTEXT.md` racine. Les trois surfaces sont
trois couches d'un même produit, pas trois domaines.

**Le statut d'une ADR se lit dans `CLAUDE.md`, pas dans le dossier.** Deux sont
barrées dans son tableau : l'ADR-006 est remplacée par l'ADR-008, et l'ADR-011
est abandonnée. Le fichier existe toujours ; il ne s'applique plus.

## Une décision structurante s'écrit avant d'être implémentée

`CLAUDE.md` l'exige : « Une décision structurante nouvelle s'écrit en ADR
**avant** d'être implémentée. » Un skill qui propose un changement d'architecture
propose donc d'abord une ADR.

## Employer le vocabulaire du domaine

Quand une sortie nomme un concept métier — titre d'issue, hypothèse, nom de
test, proposition de refonte — employer le terme du domaine tel que le projet
l'emploie : ferme, cheptel, arrivage, mortalité, réforme, collecte, alvéole,
taux de ponte, effectif, créance, clôture, organisation, poussin, pondeuse,
mise en ponte.

Pas de lot ni de bâtiment : l'ADR-009 les a retirés. Pas de file de
synchronisation ni de base locale : l'ADR-008 les a retirées. Pas de poulette :
l'ADR-021 n'a retenu que deux catégories, et la phase poulette compte en
poussin jusqu'à sa mise en ponte. Employer ces termes, c'est décrire un produit
qui n'existe pas.

Si le concept manque au vocabulaire, c'est un signal : soit on invente une
langue que le projet n'emploie pas — reconsidérer — soit il y a un vrai trou, à
noter pour `/domain-modeling`.

## Signaler les conflits d'ADR

Si une sortie contredit une ADR en vigueur, le dire franchement plutôt que de
passer outre en silence :

> _Contredit l'ADR-008 (Supabase source unique), mais mérite d'être rouvert
> parce que…_
