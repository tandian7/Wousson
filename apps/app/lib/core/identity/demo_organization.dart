/// L'organisation de demonstration, telle que le serveur la decrit
/// (ADR-025).
class DemoOrganization {
  const DemoOrganization({
    required this.id,
    required this.name,
    required this.currency,
    required this.farmIds,
  });

  final String id;
  final String name;
  final String currency;
  final Set<String> farmIds;
}
