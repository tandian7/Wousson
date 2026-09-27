import '../i18n/l10n.dart';

/// Les devises qu'une organisation peut choisir (ADR-033).
///
/// Miroir de la contrainte `organizations_default_currency_supported`.
/// Un montant deja enregistre peut porter un autre code : il s'affiche
/// alors sans decimale, suivi de son code, comme avant.
enum Currency {
  gnf('GNF', 0),
  xof('XOF', 0),
  xaf('XAF', 0),
  eur('EUR', 2),
  usd('USD', 2);

  const Currency(this.code, this.decimals);

  /// Code ISO 4217, tel que la base le stocke.
  final String code;

  /// Le franc guineen et le franc CFA n'ont pas de centimes en usage ;
  /// l'euro et le dollar en ont.
  final int decimals;

  static Currency? of(String code) {
    for (final currency in values) {
      if (currency.code == code) return currency;
    }
    return null;
  }

  String labelIn(AppLocalizations l) => switch (this) {
    Currency.gnf => l.currencyGnf,
    Currency.xof => l.currencyXof,
    Currency.xaf => l.currencyXaf,
    Currency.eur => l.currencyEur,
    Currency.usd => l.currencyUsd,
  };
}

/// Decimales d'un montant dans [code] : zero pour un code inconnu.
int currencyDecimals(String code) => Currency.of(code)?.decimals ?? 0;

/// Un montant tel qu'il se reprend dans un champ de saisie : « 1250 »,
/// « 12,50 ». Jamais arrondi a l'unite en euros : reenregistrer une
/// depense de 12,50 EUR en ferait 13.
String amountInputText(double amount, String currency) {
  final decimals = currencyDecimals(currency);
  if (decimals == 0 || amount == amount.roundToDouble()) {
    return amount.toStringAsFixed(0);
  }
  return amount.toStringAsFixed(decimals).replaceFirst('.', ',');
}
