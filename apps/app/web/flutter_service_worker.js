// Desinstallation du service worker de Flutter.
//
// POURQUOI CE FICHIER EXISTE, ET POURQUOI IL PORTE CE NOM-LA.
//
// L'application etait construite avec la strategie PWA par defaut, qui
// installe un service worker et met le bundle en cache. Le 5 septembre
// 2026, une correction publiee et verifiee sur le CDN n'atteignait pas le
// navigateur : il servait l'ancien `main.dart.js` depuis ce cache. Le
// diagnostic a demande une soiree, parce que TOUT semblait juste --
// jeton, redirection, RLS, routage -- sauf le code reellement execute.
//
// Le nom est impose : c'est celui que les navigateurs deja visites ont
// enregistre. Ils reviennent le chercher a chaque navigation ; c'est le
// seul endroit ou l'on peut leur dire de partir.
//
// CE FICHIER NE MET RIEN EN CACHE. Il vide, se desenregistre, et recharge
// les onglets ouverts pour qu'ils repartent sur le code publie. Une fois
// tous les navigateurs passes, il ne sert plus a rien -- mais il ne coute
// rien non plus, et le retirer trop tot laisserait dehors ceux qui ne sont
// pas revenus.
//
// AUCUN GESTIONNAIRE `fetch` : sans lui, le navigateur va au reseau, ce
// qui est exactement ce qu'on veut d'une application qui ne sait rien
// faire hors ligne (ADR-008).

self.addEventListener('install', () => {
  // Ne pas attendre que les anciens onglets se ferment : la mise a jour
  // doit prendre effet maintenant.
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const noms = await caches.keys();
      await Promise.all(noms.map((nom) => caches.delete(nom)));

      await self.registration.unregister();

      // Les onglets ouverts sont encore controles par l'ancien worker et
      // affichent encore l'ancien code. On les renvoie a leur propre
      // adresse : le rechargement passe alors par le reseau.
      const onglets = await self.clients.matchAll({ type: 'window' });
      for (const onglet of onglets) {
        onglet.navigate(onglet.url);
      }
    })(),
  );
});
