// Ou vit le produit : qui peut appeler les fonctions, et ou menent les
// liens qu'elles font envoyer.
//
// POURQUOI CE FICHIER EXISTE. Les trois fonctions construisaient la meme
// liste, chacune de son cote, a partir du seul secret `APP_URL`. Ce secret
// a derive : le 4 septembre 2026, aucune des trois ne repondait
// d'`Access-Control-Allow-Origin` a `https://app.wousson.com`. Le
// navigateur bloquait donc toutes les reponses -- invitation, demande de
// reinitialisation, changement de mot de passe -- sans qu'aucune fonction
// ne soit en faute, et sans que rien dans le depot ne puisse le dire.
//
// L'ORIGINE DU PRODUIT N'EST PAS UN SECRET. C'est une adresse qu'on lit
// dans une barre de navigateur. Elle vit donc ici, versionnee, et non dans
// une valeur de tableau de bord que personne ne relit. `APP_URL` reste
// accepte en plus, pour un deploiement qui ne serait pas celui-ci.
//
// LA LISTE FERMEE VIENT D'UN AUDIT (M-5). `invite-user` repondait `*` a
// tout le monde. L'autorisation reelle venait du JWT, donc l'exploitation
// supposait un jeton deja vole -- mais rien ne justifiait d'ouvrir
// l'invocation a n'importe quelle origine.

/** L'application, en production. C'est la que menent les liens envoyes. */
const APPLICATION = 'https://app.wousson.com';

/** Adresses du produit. Publiques par nature. */
const ORIGINES_PRODUIT = [
  APPLICATION,
  'https://wousson.com',
  // Poste de developpement : l'application sur 8080, le site sur 3000.
  'http://localhost:8080',
  'http://localhost:3000',
];

/** Une adresse qui ne designe que la machine qui la lit. */
const LOCALE = /^https?:\/\/(?:localhost|127\.0\.0\.1)(?::\d+)?$/;

function origineDe(valeur: string): string | null {
  try {
    return new URL(valeur).origin;
  } catch {
    return null;
  }
}

const ORIGINES = new Set(
  [
    ...ORIGINES_PRODUIT,
    Deno.env.get('APP_URL'),
    Deno.env.get('APP_URL_STAGING'),
  ]
    .filter((v): v is string => !!v)
    .map(origineDe)
    .filter((v): v is string => !!v),
);

/**
 * En-tetes CORS pour une requete donnee.
 *
 * UNE ORIGINE INCONNUE N'EN RECOIT AUCUN. Le navigateur bloque alors la
 * reponse de lui-meme : on ne renvoie pas d'`Access-Control-Allow-Origin`
 * plutot que d'en renvoyer un qui autorise.
 *
 * Sans en-tete `Origin`, la requete ne vient pas d'un navigateur : curl, un
 * script, un client mobile. Il n'y a rien a autoriser, et rien a refuser --
 * le CORS n'est pas un controle d'acces, c'est une regle de navigateur.
 *
 * `Vary: Origin` est indispensable des lors que l'en-tete depend de la
 * requete : sans lui, un cache pourrait servir la reponse d'une origine
 * autorisee a une autre.
 */
export function cors(request: Request): Record<string, string> {
  const origine = request.headers.get('Origin');
  const base: Record<string, string> = {
    'Access-Control-Allow-Headers':
      'authorization, x-client-info, apikey, content-type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    Vary: 'Origin',
  };

  if (origine && ORIGINES.has(origine)) {
    base['Access-Control-Allow-Origin'] = origine;
  }

  return base;
}

/**
 * Racine ou mene un lien envoye par courriel.
 *
 * UN LIEN DE COURRIEL NE PEUT PAS POINTER SUR LOCALHOST. Son destinataire
 * l'ouvre sur son telephone, ou `http://localhost:8080` designe son propre
 * appareil -- et rien n'y ecoute.
 *
 * C'est pourtant ce que `APP_URL` valait le 4 septembre 2026. GoTrue
 * n'honore qu'une redirection de sa liste : il deposait donc l'invite sur
 * la Site URL, c'est-a-dire l'accueil, ou il lisait « Aucun acces » -- son
 * invitation jamais acceptee, et rien nulle part pour dire pourquoi.
 *
 * Une adresse locale n'est retenue que si le BACKEND est local lui aussi.
 * Sur un projet heberge, elle ne peut designer personne.
 */
const BACKEND_LOCAL = /(?:localhost|127\.0\.0\.1)/.test(
  Deno.env.get('SUPABASE_URL') ?? '',
);

export const APP_ORIGIN: string = (() => {
  const declaree = origineDe(Deno.env.get('APP_URL') ?? '');
  if (!declaree) return APPLICATION;
  if (LOCALE.test(declaree) && !BACKEND_LOCAL) return APPLICATION;
  return declaree;
})();
