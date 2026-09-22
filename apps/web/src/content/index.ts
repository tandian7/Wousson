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

import * as enFeatures from './en/features';
import * as enGuide from './en/guide';
import * as enHelp from './en/help';
import * as enLegal from './en/legal';
import * as enMockups from './en/mockups';
import * as enPages from './en/pages';
import * as enPhotos from './en/photos';
import * as enScreens from './en/screens';
import * as enSite from './en/site';
import * as frFeatures from './features';
import type { FeatureGroup } from './features';
import * as frGuide from './guide';
import type { GuideJourney } from './guide';
import * as frHelp from './help';
import type { HelpCategory } from './help';
import * as frLegal from './legal';
import type { LegalDocument } from './legal';
import * as frMockups from './mockups';
import type { MockScreen } from './mockups';
import * as frPages from './pages';
import type { PageTexts } from './pages';
import { DOMAIN_PHOTOS, type Photo, type PhotoSet } from './photos';
import * as frPhotos from './photos';
import type { ScreenSet } from './screens';
import * as frScreens from './screens';
import type { FooterColumn, NavLink } from './site';
import * as frSite from './site';

export type SiteContent = {
  readonly description: string;
  readonly mainNav: readonly NavLink[];
  readonly footerColumns: readonly FooterColumn[];
  readonly trialUrl: string;
  readonly featureGroups: readonly FeatureGroup[];
  readonly guideJourneys: readonly GuideJourney[];
  readonly helpCategories: readonly HelpCategory[];
  readonly legalDocuments: readonly LegalDocument[];
  readonly publisherPlace: string;
  readonly domainScreens: Readonly<Record<string, MockScreen>>;
  readonly photos: PhotoSet;
  readonly screenshots: ScreenSet;
  readonly pages: PageTexts;
};

const CONTENT: Readonly<Record<Locale, SiteContent>> = {
  fr: {
    description: frSite.SITE_DESCRIPTION,
    mainNav: frSite.MAIN_NAV,
    footerColumns: frSite.FOOTER_COLUMNS,
    trialUrl: frSite.TRIAL_URL,
    featureGroups: frFeatures.FEATURE_GROUPS,
    guideJourneys: frGuide.GUIDE_JOURNEYS,
    helpCategories: frHelp.HELP_CATEGORIES,
    legalDocuments: frLegal.LEGAL_DOCUMENTS,
    publisherPlace: frLegal.PUBLISHER.place,
    domainScreens: frMockups.DOMAIN_SCREENS,
    photos: frPhotos.PHOTOS,
    screenshots: frScreens.SCREENSHOTS,
    pages: frPages.PAGES,
  },
  en: {
    description: enSite.SITE_DESCRIPTION,
    mainNav: enSite.MAIN_NAV,
    footerColumns: enSite.FOOTER_COLUMNS,
    trialUrl: enSite.TRIAL_URL,
    featureGroups: enFeatures.FEATURE_GROUPS,
    guideJourneys: enGuide.GUIDE_JOURNEYS,
    helpCategories: enHelp.HELP_CATEGORIES,
    legalDocuments: enLegal.LEGAL_DOCUMENTS,
    publisherPlace: enLegal.PUBLISHER_PLACE,
    domainScreens: enMockups.DOMAIN_SCREENS,
    photos: enPhotos.PHOTOS,
    screenshots: enScreens.SCREENSHOTS,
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

/** Les domaines qui ont leur propre page. */
export function featurePages(c: SiteContent): readonly FeatureGroup[] {
  return c.featureGroups.filter((group) => group.page !== undefined);
}

export function findFeatureGroup(c: SiteContent, slug: string) {
  return c.featureGroups.find((group) => group.slug === slug);
}

export function findGuideJourney(c: SiteContent, slug: string) {
  return c.guideJourneys.find((journey) => journey.slug === slug);
}

export function findHelpCategory(c: SiteContent, slug: string) {
  return c.helpCategories.find((category) => category.slug === slug);
}

export function findLegalDocument(c: SiteContent, slug: string) {
  return c.legalDocuments.find((doc) => doc.slug === slug);
}

export function domainPhoto(c: SiteContent, slug: string): Photo | undefined {
  const key = DOMAIN_PHOTOS[slug];
  return key ? c.photos[key] : undefined;
}

/** Les faits juridiques que l’éditeur n’a pas encore communiqués. */
export function legalPending(c: SiteContent): readonly string[] {
  return c.legalDocuments.flatMap((doc) =>
    doc.articles.flatMap((article) =>
      article.blocks.flatMap((block) =>
        block.kind === 'facts'
          ? block.items.filter((i) => i.value === null).map((i) => i.term)
          : [],
      ),
    ),
  );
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
    fr.featureGroups.map((g) => `${g.slug}${g.page ? '+page' : ''}`),
    en.featureGroups.map((g) => `${g.slug}${g.page ? '+page' : ''}`),
  );
  same(
    'fonctionnalités',
    fr.featureGroups.flatMap((g) => g.features.map((f) => f.slug)),
    en.featureGroups.flatMap((g) => g.features.map((f) => f.slug)),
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
    'documents',
    fr.legalDocuments.map((d) => `${d.slug}:${d.articles.length}`),
    en.legalDocuments.map((d) => `${d.slug}:${d.articles.length}`),
  );
  same('écrans', Object.keys(fr.domainScreens), Object.keys(en.domainScreens));

  if (errors.length > 0) {
    throw new Error(
      `Le site anglais ne suit pas le français (ADR-022) :\n${errors.join('\n')}`,
    );
  }
}

checkParity();
