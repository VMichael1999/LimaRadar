import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/dto/route_dto.dart';
import '../../../../domain/rules/route_catalog.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/transit/bus_avatar.dart';
import '../../../widgets/transit/bus_livery.dart';
import '../../../widgets/transit/route_card.dart';
import '../home_providers.dart';
import 'favorite_routes_controller.dart';
import 'live_route_sections.dart';
import 'route_details_view.dart';
import '../../../widgets/skeleton.dart';
import 'routes_search_viewmodel.dart';

/// Pestaña «Rutas»: «Todas las rutas» con búsqueda local.
class CompaniesView extends ConsumerStatefulWidget {
  const CompaniesView({super.key});

  @override
  ConsumerState<CompaniesView> createState() => _CompaniesViewState();
}

class _CompaniesViewState extends ConsumerState<CompaniesView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
    });
  }

  /// Catálogo y, detrás, qué rutas tienen buses en vivo.
  Future<void> _load({bool force = false}) async {
    await ref.read(routesSearchViewModelProvider.notifier).load(force: force);
    // Sin esperarla: la lista ya se puede usar.
    if (mounted) unawaited(_checkLive(force: force));
  }

  Future<void> _checkLive({bool force = false}) => ref
      .read(companyLiveRoutesProvider.notifier)
      .check(ref.read(routesSearchViewModelProvider).routes, force: force);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(routesSearchViewModelProvider);
    final viewModel = ref.read(routesSearchViewModelProvider.notifier);
    final routes = filterRoutes(state.routes, state.query);
    // El mapa también carga este catálogo: si ya lo estaba pidiendo, [_load]
    // no lo espera y la revisión sale cuando llega.
    ref.listen(routesSearchViewModelProvider.select((s) => s.status), (_, s) {
      if (s == LoadStatus.ready) unawaited(_checkLive());
    });

    final palette = context.palette;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabecera blanca (superficie) con título, total y buscador; la
          // lista va debajo sobre el fondo.
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border(bottom: BorderSide(color: palette.divider)),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, top + 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Row(
                      children: [
                        Flexible(
                          child: Semantics(
                            header: true,
                            child: const Text(
                              'Todas las rutas',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (state.status == LoadStatus.ready)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${routes.length}',
                              semanticsLabel: '${routes.length} rutas',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SearchField(
                    hint: 'Buscar ruta, código o empresa',
                    query: state.query,
                    onChanged: viewModel.onQueryChanged,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: _content(context, state, viewModel, routes),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(
    BuildContext context,
    RoutesSearchState state,
    RoutesSearchViewModel viewModel,
    List<RouteDto> routes,
  ) {
    switch (state.status) {
      case LoadStatus.idle:
      case LoadStatus.loading:
        final bottom = MediaQuery.paddingOf(context).bottom;
        return SkeletonGroup(
          label: 'Cargando rutas',
          child: ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 16),
            itemCount: skeletonWidths.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => SkeletonRowCard(
              leadingSize: 64,
              leadingRadius: 12,
              first: skeletonWidths[i].$1,
              second: skeletonWidths[i].$2,
            ),
          ),
        );
      case LoadStatus.error:
        return ErrorRetry(
          icon: Icons.cloud_off_rounded,
          message: state.error ?? 'No pudimos cargar las rutas.',
          onRetry: () => _load(force: true),
        );
      case LoadStatus.ready:
        if (routes.isEmpty) {
          return EmptyHint(
            image: 'assets/map/red_rutas.png',
            text: state.query.trim().isEmpty
                ? 'No hay rutas disponibles.'
                : 'Nada coincide con «${state.query.trim()}».',
          );
        }
        final favoriteKeys = ref.watch(favoriteRoutesProvider);
        final favorites = ref.read(favoriteRoutesProvider.notifier);
        final live = ref.watch(companyLiveRoutesProvider);
        return RouteSections<RouteDto>(
          header: liveRoutesHeader(live),
          sections: liveRouteSections(
            routes: routes,
            idOf: FavoriteRoutesController.keyOf,
            favoriteIds: favoriteKeys,
            live: live,
          ),
          onRefresh: () => _load(force: true),
          tile: (r) => RouteTile(
            key: ValueKey(FavoriteRoutesController.keyOf(r)),
            route: r,
            favorite: favoriteKeys.contains(FavoriteRoutesController.keyOf(r)),
            live: live.liveIds.contains(FavoriteRoutesController.keyOf(r)),
            onTap: () => _openRoute(r),
            onToggleFavorite: () => favorites.toggle(r),
          ),
        );
    }
  }

  Future<void> _openRoute(RouteDto route) async {
    final user = ref.read(mapViewModelProvider).userLocation;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RouteDetailsView(route: route, userLocation: user),
      ),
    );
    if (mounted) unawaited(_checkLive());
  }
}

/// Una sección de [RouteSections].
class RouteSection<T> {
  const RouteSection({
    required this.routes,
    this.label,
    this.star = false,
    this.live = false,
  });

  final List<T> routes;

  /// Título, sin la cantidad. Sin él, las tarjetas van directas.
  final String? label;

  /// Marca del título: estrella de favoritas o señal en vivo.
  final bool star;
  final bool live;
}

/// Lista de rutas por secciones.
/// Las secciones vacías no se muestran.
class RouteSections<T> extends StatelessWidget {
  const RouteSections({
    super.key,
    required this.sections,
    required this.tile,
    required this.onRefresh,
    this.header,
  });

  final List<RouteSection<T>> sections;
  final Widget Function(T route) tile;
  final Future<void> Function() onRefresh;

  /// Aviso encima de la primera sección.
  final Widget? header;

  static Widget _label(RouteSection<Object?> section) => _SectionLabel(
    text: '${section.label} · ${section.routes.length}',
    star: section.star,
    live: section.live,
  );

  @override
  Widget build(BuildContext context) {
    // El cuerpo pasa bajo la barra de navegación (extendBody).
    final bottom = MediaQuery.paddingOf(context).bottom;
    final visible = [
      for (final section in sections)
        if (section.routes.isNotEmpty) section,
    ];
    // Horizontal: dos columnas (cuadrícula) para no dejar las tarjetas
    // estiradas y vacías a todo el ancho. Las etiquetas de sección van
    // en su propia fila completa.
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    if (landscape) {
      const padding = EdgeInsets.fromLTRB(16, 8, 16, 0);
      return RefreshIndicator(
        color: AppColors.accent,
        onRefresh: onRefresh,
        child: CustomScrollView(
          slivers: [
            if (header != null)
              SliverPadding(
                padding: padding,
                sliver: SliverToBoxAdapter(child: header),
              ),
            for (final section in visible) ...[
              if (section.label != null)
                SliverPadding(
                  padding: padding,
                  sliver: SliverToBoxAdapter(child: _label(section)),
                ),
              SliverPadding(
                padding: padding,
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 440,
                    mainAxisExtent: 98,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => tile(section.routes[i]),
                    childCount: section.routes.length,
                  ),
                ),
              ),
            ],
            SliverPadding(padding: EdgeInsets.only(bottom: bottom + 16)),
          ],
        ),
      );
    }

    final items = <Widget>[
      if (header case final header?) header,
      for (final section in visible) ...[
        if (section.label != null) _label(section),
        for (final r in section.routes) tile(r),
      ],
    ];
    return RefreshIndicator(
      color: AppColors.accent,
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottom + 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, index) => items[index],
      ),
    );
  }
}

/// Título de sección de la lista («Tus favoritas · 2», «Otras rutas · 57»).
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.text,
    this.star = false,
    this.live = false,
  });

  final String text;
  final bool star;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            if (star) ...[
              Image.asset(
                'assets/map/favorita.png',
                width: 24,
                height: 24,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 8),
            ],
            if (live) ...[
              const SizedBox(
                width: 24,
                height: 24,
                child: Icon(
                  Icons.sensors_rounded,
                  size: 22,
                  color: AppColors.live,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              text.toUpperCase(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
                color: context.palette.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de ruta: bus de costado, nombre, código, empresa, origen →
/// destino y la estrella de favorita.
class RouteTile extends StatelessWidget {
  const RouteTile({
    super.key,
    required this.route,
    required this.onTap,
    this.favorite = false,
    this.live = false,
    this.onToggleFavorite,
  });

  final RouteDto route;
  final VoidCallback onTap;
  final bool favorite;

  /// Tiene buses transmitiendo ahora.
  final bool live;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final ends = splitEndpoints(route.endpoints);
    final code = route.code;
    return RouteCard(
      // Bus de costado con los colores de la empresa.
      leading: SideBusAvatar(livery: BusLivery.forCompany(route.companyId)),
      title: route.name,
      tag: code == route.name ? null : code,
      company: route.companyLabel,
      detail: RouteCardText(
        ends == null ? route.title : '${ends.from} → ${ends.to}',
        live: live,
      ),
      onTap: onTap,
      favorite: favorite,
      onToggleFavorite: onToggleFavorite,
    );
  }
}

/// Buscador con lupa a la izquierda y ✕ a la derecha (solo con texto) que
/// borra la búsqueda. Si [query] llega vacía desde afuera (al volver al
/// mapa), el campo también se limpia.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.query = '',
  });

  final String hint;
  final ValueChanged<String> onChanged;

  /// Búsqueda actual del ViewModel.
  final String query;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.query,
  );

  @override
  void didUpdateWidget(SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query.isEmpty && _controller.text.isNotEmpty) {
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Borrar búsqueda',
                  onPressed: _clear,
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
        filled: true,
        fillColor: context.palette.surface2,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent, width: 2),
        ),
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({
    super.key,
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: context.palette.ink3),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: context.palette.ink2),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.text, this.icon, this.image});

  final String text;
  final IconData? icon;

  /// Ilustración 3D en lugar de [icon].
  final String? image;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (image case final image?) ...[
              Image.asset(image, width: 150, excludeFromSemantics: true),
              const SizedBox(height: 16),
            ] else if (icon != null) ...[
              Icon(icon, size: 40, color: context.palette.ink3),
              const SizedBox(height: 12),
            ],
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: context.palette.ink3),
            ),
          ],
        ),
      ),
    );
  }
}
