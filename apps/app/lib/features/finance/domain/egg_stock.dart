/// La vente demande-t-elle plus d'œufs qu'il n'en reste (ADR-046) ?
///
/// [requested] vaut `null` quand l'unité ne se compte pas en œufs ;
/// [stock] vaut `null` tant qu'il n'est pas lu. Dans les deux cas, rien
/// n'est dit : le serveur reste juge. Un stock négatif compte pour zéro.
bool exceedsEggStock({required int? requested, required int? stock}) {
  if (requested == null || stock == null) return false;
  return requested > (stock < 0 ? 0 : stock);
}
