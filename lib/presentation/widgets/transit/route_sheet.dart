import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/config/app_config.dart';
import '../../../core/format/format.dart';
import '../../../domain/dto/walk_path_dto.dart';
import '../../theme/app_theme.dart';

/// Hoja deslizable (panel lateral en horizontal) con la cabecera fija y la
/// lista de paraderos debajo, que se abre en el más cercano al usuario.
class RouteSheet extends StatefulWidget {
  const RouteSheet({
    super.key,
    required this.sidePanel,
    required this.initialSize,
    required this.header,
    required this.stops,
    this.notices = const [],
    this.nearestIndex,
    this.nearest,
  });

  final bool sidePanel;
  final double initialSize;
  final Widget header;

  /// Avisos encima de los paraderos.
  final List<Widget> notices;
  final List<Widget> stops;

  /// Posición en [stops] del paradero más cercano.
  final int? nearestIndex;

  /// Lo que identifica a ese paradero: si cambia (al cargar o al cambiar de
  /// sentido), la lista vuelve a colocarse en él.
  final Object? nearest;

  @override
  State<RouteSheet> createState() => _RouteSheetState();
}

class _RouteSheetState extends State<RouteSheet> {
  static const double _minSize = 0.26;
  static const double _maxSize = 0.88;

  /// Trozo del paradero anterior que asoma: dice que hay más hacia arriba.
  static const double _previousPeek = 36;
  static const double _flingVelocity = 700;

  final _nearestKey = GlobalKey();
  final _sheet = DraggableScrollableController();

  /// La lista sigue al paradero más cercano hasta que el usuario la desliza:
  /// un aviso que llega después no la descoloca.
  bool _following = true;

  @override
  void initState() {
    super.initState();
    _revealSoon();
  }

  @override
  void didUpdateWidget(RouteSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.nearest != oldWidget.nearest) _following = true;
    _revealSoon();
  }

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  void _revealSoon() {
    if (!_following || widget.nearestIndex == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  void _reveal() {
    final target = _nearestKey.currentContext;
    if (!mounted || !_following || target == null) return;
    final render = target.findRenderObject()!;
    final position = Scrollable.of(target).position;
    final top = RenderAbstractViewport.of(render).getOffsetToReveal(render, 0);
    final offset = (top.offset - _previousPeek).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((offset - position.pixels).abs() >= 1) position.jumpTo(offset);
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.direction != ScrollDirection.idle) _following = false;
    return false;
  }

  /// La lista ya no empieza arriba del todo, y a mitad de lista el dedo la
  /// desliza en vez de mover la hoja: para eso está la cabecera.
  void _dragSheet(DragUpdateDetails details) {
    if (!_sheet.isAttached) return;
    final size = _sheet.size - _sheet.pixelsToSize(details.delta.dy);
    _sheet.jumpTo(size.clamp(_minSize, _maxSize));
  }

  void _flingSheet(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (!_sheet.isAttached || velocity.abs() < _flingVelocity) return;
    _sheet.animateTo(
      velocity < 0
          ? _maxSize
          : _sheet.size > widget.initialSize
          ? widget.initialSize
          : _minSize,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sidePanel) {
      return _surface(
        context,
        const BorderRadius.horizontal(right: Radius.circular(16)),
        SafeArea(bottom: false, right: false, child: _list(context, null)),
      );
    }
    return DraggableScrollableSheet(
      controller: _sheet,
      initialChildSize: widget.initialSize,
      minChildSize: _minSize,
      maxChildSize: _maxSize,
      builder: (context, controller) => _surface(
        context,
        const BorderRadius.vertical(top: Radius.circular(16)),
        _list(context, controller),
      ),
    );
  }

  Widget _list(BuildContext context, ScrollController? controller) {
    return NotificationListener<UserScrollNotification>(
      onNotification: _onUserScroll,
      child: CustomScrollView(
        controller: controller,
        primary: false,
        slivers: [
          PinnedHeaderSliver(
            child: widget.sidePanel
                ? widget.header
                : GestureDetector(
                    onVerticalDragUpdate: _dragSheet,
                    onVerticalDragEnd: _flingSheet,
                    child: widget.header,
                  ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            // Todos los paraderos de una vez: para colocar la lista en uno hay
            // que saber cuánto miden los anteriores.
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...widget.notices,
                  for (final (i, stop) in widget.stops.indexed)
                    i == widget.nearestIndex
                        ? KeyedSubtree(key: _nearestKey, child: stop)
                        : stop,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _surface(BuildContext context, BorderRadius radius, Widget child) =>
      Material(
        color: context.palette.surface,
        elevation: 12,
        shadowColor: Colors.black45,
        clipBehavior: Clip.antiAlias,
        borderRadius: radius,
        child: child,
      );
}

/// Aclaración gris encima de los paraderos.
class SheetInfoLine extends StatelessWidget {
  const SheetInfoLine({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Icon(icon, size: 18, color: context.palette.ink3),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: context.palette.ink2)),
        ),
      ],
    ),
  );
}

/// Paradero en la línea de tiempo, del color del sentido. Los demás son filas
/// sin caja: solo resalta el más cercano al usuario, en una tarjeta.
class TimelineStop extends StatelessWidget {
  const TimelineStop({
    super.key,
    required this.name,
    required this.side,
    required this.index,
    required this.count,
    this.nearestIndex,
    this.nearestMeters,
    this.walk,
    this.arrival,
    this.time,
    this.onTap,
  });

  final String name;

  /// Lado del sentido (`A` celeste, `B` rojo).
  final String side;

  /// Posición entre los [count] paraderos del sentido, y la del más cercano.
  final int index;
  final int count;
  final int? nearestIndex;

  /// Distancia del usuario al más cercano, en línea recta.
  final double? nearestMeters;

  /// Camino a pie hasta él, si se conoce.
  final WalkPathDto? walk;

  /// Próximo bus, al pie de la tarjeta del más cercano.
  final Widget? arrival;

  /// Hora programada, si se conoce.
  final String? time;
  final VoidCallback? onTap;

  static const double _dotSize = 14;
  static const double _nearestDotSize = 20;

  /// Centra el punto con el nombre, en la primera línea de la tarjeta.
  static const double _nearestDotTop = 17;

  @override
  Widget build(BuildContext context) {
    final nearest = index == nearestIndex;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 28, child: _rail(context, nearest)),
          const SizedBox(width: 6),
          Expanded(child: nearest ? _card(context) : _row(context)),
        ],
      ),
    );
  }

  Widget _rail(BuildContext context, bool nearest) {
    final color = AppColors.side(side);
    Widget line({required bool hidden}) => Container(
      width: 3,
      color: hidden ? Colors.transparent : color.withValues(alpha: 0.35),
    );
    final size = nearest ? _nearestDotSize : _dotSize;
    final above = line(hidden: index == 0);
    return Column(
      children: [
        if (nearest)
          SizedBox(height: _nearestDotTop, child: above)
        else
          Expanded(child: above),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: nearest ? color : context.palette.surface,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 3),
            boxShadow: nearest
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.3),
                      spreadRadius: 4,
                    ),
                  ]
                : null,
          ),
        ),
        Expanded(child: line(hidden: index == count - 1)),
      ],
    );
  }

  Widget _row(BuildContext context) {
    final palette = context.palette;
    final nearestIndex = this.nearestIndex;
    // Los que quedan antes del tuyo importan menos.
    final passed = nearestIndex != null && index < nearestIndex;
    final divided = index != count - 1 && index + 1 != nearestIndex;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: divided
            ? Border(bottom: BorderSide(color: palette.divider))
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: TextStyle(
                        color: passed ? palette.ink3 : palette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (time case final time?) _time(time, palette.ink3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final palette = context.palette;
    final accent = palette.sideText(side);
    final arrival = this.arrival;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: palette.sideSoft(side),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    // Con la llegada en vivo, la hora programada confunde.
                    if (time case final time? when arrival == null)
                      _time(time, palette.ink2),
                  ],
                ),
                const SizedBox(height: 2),
                _distance(accent),
                if (arrival != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Divider(
                      height: 1,
                      color: accent.withValues(alpha: 0.25),
                    ),
                  ),
                  arrival,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// «11 min a pie · 850 m»; sin camino por las calles, solo la distancia en
  /// línea recta. Si ya está allí, lo dice en vez de «0 m».
  Widget _distance(Color color) {
    final minutes = walk?.minutes;
    final meters = minutes == null ? nearestMeters : walk!.meters;
    final distance = meters == null ? null : formatDistance(meters);
    final there = (nearestMeters ?? double.infinity) < AppConfig.atStopMeters;
    final text = there
        ? 'Estás en este paradero'
        : [
            minutes == null ? 'Más cercano a ti' : '$minutes min a pie',
            if (distance != null) distance,
          ].join(' · ');
    return Row(
      children: [
        Icon(
          there
              ? Icons.my_location_rounded
              : minutes == null
              ? Icons.near_me_outlined
              : Icons.directions_walk_rounded,
          size: 16,
          color: color,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            semanticsLabel: there || minutes == null
                ? null
                : 'Más cercano a ti, $text',
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  static Widget _time(String time, Color color) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Text(
      time,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
