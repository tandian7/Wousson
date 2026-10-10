/**
 * Le contenu du site, dans une langue.
 *
 * LES PAGES LISENT ICI, JAMAIS UN FICHIER DE LANGUE DIRECTEMENT. Le
 * français est le modèle ; l’anglais (`en/`) porte les mêmes types, et
 * `checkParity` fait échouer la construction si un domaine, un parcours,
 * une rubrique ou un document existe dans une langue et pas dans l’autre
 * (ADR-022). Une page anglaise manquante ne se remarquerait pas autrement :
 * le sélecteur de langue mènerait à une 404.
 */

import type { Locale } from '@/i18n/locale';

import type { BlogArticle } from './blog';
import * as frBlog from './blog';
import * as enBlog from './en/blog';
import * as enFeatures from './en/features';
import * as enGuide from './en/guide';
import * as enHelp from './en/help';
import * as enLegal from './en/legal';
import * as enPages from './en/pages';
import * as enSite from './en/site';
import * as frFeatures from './features';
import type { FeatureGroup } from './features';
import * as frGuide from './guide';
import type { GuideJourney } from './guide';
import * as frHelp from './help';
import type { HelpCategory } from './help';
import * as frLegal from './legal';
import type { LegalDocument } from './legal';
import * as frPages from './pages';
import type { PageTexts } from './pages';
import type { FooterColumn, NavLink } from './site';
import * as frSite from './site';

export type SiteContent = {
  readonly description: string;
  readonly mainNav: readonly NavLink[];
  readonly footerColumns: readonly FooterColumn[];
  readonly trialUrl: string;
  readonly whatsappUrl: string;
  readonly featureGroups: readonly FeatureGroup[];
  readonly guideJourneys: readonly GuideJourney[];
  readonly helpCategories: readonly HelpCategory[];
  readonly legalDocuments: readonly LegalDocument[];
  readonly blogArticles: readonly BlogArticle[];
  readonly pages: PageTexts;
};

const CONTENT: Readonly<Record<Locale, SiteContent>> = {
  fr: {
    description: frSite.SITE_DESCRIPTION,
    mainNav: frSite.MAIN_NAV,
    footerColumns: frSite.FOOTER_COLUMNS,
    trialUrl: frSite.TRIAL_URL,
    whatsappUrl: frSite.WHATSAPP_URL,
    featureGroups: frFeatures.FEATURE_GROUPS,
    guideJourneys: frGuide.GUIDE_JOURNEYS,
    helpCategories: frHelp.HELP_CATEGORIES,
    legalDocuments: frLegal.LEGAL_DOCUMENTS,
    blogArticles: frBlog.BLOG_ARTICLES,
    pages: frPages.PAGES,
  },
  en: {
    description: enSite.SITE_DESCRIPTION,
    mainNav: enSite.MAIN_NAV,
    footerColumns: enSite.FOOTER_COLUMNS,
    trialUrl: enSite.TRIAL_URL,
    whatsappUrl: enSite.WHATSAPP_URL,
    featureGroups: enFeatures.FEATURE_GROUPS,
    guideJourneys: enGuide.GUIDE_JOURNEYS,
    helpCategories: enHelp.HELP_CATEGORIES,
    legalDocuments: enLegal.LEGAL_DOCUMENTS,
    blogArticles: enBlog.BLOG_ARTICLES,
    pages: enPages.PAGES,
  },
};

export function content(locale: Locale): SiteContent {
  return CONTENT[locale];
}

/** Chaque langue écrite dans sa propre langue : « Français », « English ». */
export function languageNames(): Readonly<Record<Locale, string>> {
  return {
    fr: CONTENT.fr.pages.chrome.languageName,
    en: CONTENT.en.pages.chrome.languageName,
  };
}

export function findGuideJourney(c: SiteContent, slug: string) {
  return c.guideJourneys.find((journey) => journey.slug === slug);
}

export function findHelpCategory(c: SiteContent, slug: string) {
  return c.helpCategories.find((category) => category.slug === slug);
}

export function findBlogArticle(c: SiteContent, slug: string) {
  return c.blogArticles.find((article) => article.slug === slug);
}

export function findLegalDocument(c: SiteContent, slug: string) {
  return c.legalDocuments.find((doc) => doc.slug === slug);
}

/**
 * Les mêmes pages dans les deux langues.
 *
 * Les slugs sont des segments d’URL : l’anglais garde ceux du français,
 * pour que `/en` + le chemin d’une page française soit toujours sa
 * traduction. Une divergence lève ici, donc au premier import, donc à la
 * construction.
 */
function checkParity(): void {
  const fr = CONTENT.fr;
  const errors: string[] = [];

  function same(what: string, a: readonly string[], b: readonly string[]) {
    if (a.join('|') !== b.join('|')) {
      errors.push(`${what} : fr [${a.join(', ')}] / en [${b.join(', ')}]`);
    }
  }

  const en = CONTENT.en;
  same(
    'domaines',
    fr.featureGroups.map((g) => g.slug),
    en.featureGroups.map((g) => g.slug),
  );
  same(
    'parcours',
    fr.guideJourneys.map((j) => `${j.slug}:${j.audience}`),
    en.guideJourneys.map((j) => `${j.slug}:${j.audience}`),
  );
  same(
    'rubriques',
    fr.helpCategories.flatMap((c) => [
      c.slug,
      ...c.articles.map((a) => a.slug),
    ]),
    en.helpCategories.flatMap((c) => [
      c.slug,
      ...c.articles.map((a) => a.slug),
    ]),
  );
  same(
    'articles du blog',
    fr.blogArticles.map((a) => `${a.slug}:${a.published}`),
    en.blogArticles.map((a) => `${a.slug}:${a.published}`),
  );
  same(
    'documents',
    fr.legalDocuments.map((d) => `${d.slug}:${d.articles.length}`),
    en.legalDocuments.map((d) => `${d.slug}:${d.articles.length}`),
  );

  // Un lien du guide vers une rubrique ou un domaine renommé mènerait à
  // une 404 sans que rien ne casse à la compilation.
  for (const [slug, related] of Object.entries(frGuide.GUIDE_RELATED)) {
    if (!findGuideJourney(fr, slug)) {
      errors.push(`GUIDE_RELATED : parcours inconnu ${slug}`);
    }
    if (related.help && !findHelpCategory(fr, related.help)) {
      errors.push(`GUIDE_RELATED : rubrique inconnue ${related.help}`);
    }
  }

  if (errors.length > 0) {
    throw new Error(
      `Le contenu du site est incohérent (ADR-022) :\n${errors.join('\n')}`,
    );
  }
}

checkParity();
