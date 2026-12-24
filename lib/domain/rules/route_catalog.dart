import '../dto/route_dto.dart';

/// Empresa con sus rutas, derivada del catálogo.
class CompanyGroup {
  const CompanyGroup({
    required this.companyId,
    required this.name,
    this.alias,
    required this.routes,
  });

  final int companyId;
  final String name;
  final String? alias;
  final List<RouteDto> routes;

  String get label => alias ?? name;
}

/// Agrupa por `companyId` conservando el orden de aparición. Si el
/// alias varía entre rutas de la misma empresa, se usa el primero.
List<CompanyGroup> groupRoutesByCompany(List<RouteDto> routes) {
  final byCompany = <int, List<RouteDto>>{};
  for (final route in routes) {
    byCompany.putIfAbsent(route.companyId, () => []).add(route);
  }
  final groups = [
    for (final entry in byCompany.entries)
      CompanyGroup(
        companyId: entry.key,
        name: entry.value.first.companyName,
        alias: entry.value.first.companyAlias,
        routes: entry.value,
      ),
  ];
  groups.sort(
    (a, b) =>
        normalizeSearchText(a.label).compareTo(normalizeSearchText(b.label)),
  );
  return groups;
}

/// Filtra empresas por nombre, alias o por cualquiera de sus rutas.
List<CompanyGroup> filterCompanies(List<CompanyGroup> companies, String query) {
  final q = normalizeSearchText(query);
  return [
    for (final company in companies)
      if (q.isEmpty ||
          normalizeSearchText(company.name).contains(q) ||
          normalizeSearchText(company.alias ?? '').contains(q) ||
          company.routes.any((r) => routeMatchesQuery(r, q)))
        company,
  ];
}

/// Filtra rutas localmente, sin red.
List<RouteDto> filterRoutes(List<RouteDto> routes, String query) {
  final q = normalizeSearchText(query);
  if (q.isEmpty) return routes;
  return [
    for (final route in routes)
      if (routeMatchesQuery(route, q)) route,
  ];
}

/// Campos comparados: nombre/código de ruta, alias de ruta, origen-destino,
/// empresa y alias de empresa.
bool routeMatchesQuery(RouteDto route, String normalizedQuery) {
  if (normalizedQuery.isEmpty) return true;
  final fields = [
    route.name,
    route.code ?? '',
    route.endpoints ?? '',
    route.companyName,
    route.companyAlias ?? '',
  ];
  return fields.any((f) => normalizeSearchText(f).contains(normalizedQuery));
}

/// Minúsculas, sin tildes y con espacios colapsados.
String normalizeSearchText(String text) {
  const from = 'áàäâéèëêíìïîóòöôúùüûñ';
  const to = 'aaaaeeeeiiiioooouuuun';
  final lower = text.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    final i = from.indexOf(char);
    buffer.write(i >= 0 ? to[i] : char);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Origen y destino de «Los Faroles - Plaza Naranja». `null` si el
/// texto no trae los dos extremos separados por un guion.
({String from, String to})? splitEndpoints(String? endpoints) {
  final text = endpoints?.trim();
  if (text == null || text.isEmpty) return null;
  // Primero « - » (los nombres pueden llevar guiones internos), luego «-».
  final separator = text.contains(' - ') ? ' - ' : '-';
  final i = text.indexOf(separator);
  if (i <= 0) return null;
  final from = text.substring(0, i).trim();
  final to = text.substring(i + separator.length).trim();
  if (from.isEmpty || to.isEmpty) return null;
  return (from: from, to: to);
}
