import type { NextConfig } from 'next';

const nextConfig: NextConfig = {
  /*
   * EXPORT STATIQUE. Le site n'a aucune logique serveur : toutes les
   * pages sont pre-rendues, y compris les routes dynamiques, le plan du site et
   * robots.txt. Un runtime Next n'apporterait rien et coute une fonction
   * serverless par requete.
   *
   * Il coutait meme davantage : compile depuis Windows, le bundle de cette
   * fonction embarquait des chemins a antislash que Linux lisait comme des
   * echappements, et toutes les pages repondaient 502.
   */
  output: 'export',

  // Sans serveur pour negocier, chaque page est un dossier avec son
  // index.html. C'est ce qui rend /guide servible tel quel.
  trailingSlash: true,

  // Pas de serveur, donc pas d'optimisation a la volee : les photos sont
  // deja converties en WebP a la bonne largeur (src/assets/photos/).
  images: { unoptimized: true },

  // Deux mises en page racines, une par langue (ADR-022) : la page 404
  // commune passe par `app/global-not-found.tsx`.
  experimental: { globalNotFound: true },

  reactStrictMode: true,
  poweredByHeader: false,
};

export default nextConfig;
