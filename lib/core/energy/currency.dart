/// The currencies of the bill. Choosing one converts nothing: it says what the prices typed
/// by the user are in.
enum Currency {
  eur('EUR', '€', maxPrice: 2, exampleBuy: 0.25, exampleSell: 0.10),
  chf('CHF', 'CHF', maxPrice: 2, exampleBuy: 0.30, exampleSell: 0.10),
  gbp('GBP', '£', maxPrice: 2, exampleBuy: 0.25, exampleSell: 0.15),
  usd('USD', r'$', maxPrice: 2, exampleBuy: 0.18, exampleSell: 0.05),
  cad('CAD', r'$', maxPrice: 2, exampleBuy: 0.18, exampleSell: 0.05),
  aud('AUD', r'$', maxPrice: 2, exampleBuy: 0.35, exampleSell: 0.05),
  nzd('NZD', r'$', maxPrice: 2, exampleBuy: 0.35, exampleSell: 0.15),
  brl('BRL', r'R$', maxPrice: 10, exampleBuy: 0.95, exampleSell: 0.60),
  mxn('MXN', r'$', maxPrice: 30, exampleBuy: 2.50, exampleSell: 1),
  zar('ZAR', 'R', maxPrice: 30, exampleBuy: 3.50, exampleSell: 1),
  pln('PLN', 'zł', maxPrice: 10, exampleBuy: 1.10, exampleSell: 0.40),
  czk('CZK', 'Kč', maxPrice: 50, exampleBuy: 6, exampleSell: 1.50),
  sek('SEK', 'kr', maxPrice: 20, exampleBuy: 2, exampleSell: 0.50),
  nok('NOK', 'kr', maxPrice: 20, exampleBuy: 1.50, exampleSell: 0.50),
  dkk('DKK', 'kr', maxPrice: 20, exampleBuy: 2.50, exampleSell: 0.60),
  huf('HUF', 'Ft', maxPrice: 500, exampleBuy: 40, exampleSell: 5, decimals: 0),
  ron('RON', 'lei', maxPrice: 10, exampleBuy: 1.30, exampleSell: 0.40);

  const Currency(
    this.code,
    this.symbol, {
    required this.maxPrice,
    required this.exampleBuy,
    required this.exampleSell,
    this.decimals = 2,
  });

  final String code;
  final String symbol;

  /// Per kWh. Far above any real price: catches cents typed as whole units.
  final int maxPrice;

  /// Made up, to show how a price is written.
  final double exampleBuy;
  final double exampleSell;

  /// Of an amount. Prices always keep theirs.
  final int decimals;

  static Currency? ofCode(String? code) => values.where((c) => c.code == code).firstOrNull;
}
