import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../domain/dto/place_suggestion_dto.dart';
import '../../../theme/app_theme.dart';
import 'place_search_viewmodel.dart';
import '../../../widgets/skeleton.dart';
import '../home_providers.dart';

/// Lo que devuelve la búsqueda: un lugar o «elegir en el mapa».
class PlaceSearchResult {
  const PlaceSearchResult.place(PlaceSuggestionDto this.place);
  const PlaceSearchResult.pickOnMap() : place = null;

  final PlaceSuggestionDto? place;
}

/// Pantalla de búsqueda de dirección.
class PlaceSearchView extends ConsumerStatefulWidget {
  const PlaceSearchView({super.key});

  @override
  ConsumerState<PlaceSearchView> createState() => _PlaceSearchViewState();
}

class _PlaceSearchViewState extends ConsumerState<PlaceSearchView> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(placeSearchViewModelProvider);
    final viewModel = ref.read(placeSearchViewModelProvider.notifier);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: context.palette.divider, width: 1.5),
    );

    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Volver',
                onPressed: () => Navigator.of(context).maybePop(),
                style: IconButton.styleFrom(
                  backgroundColor: context.palette.surface,
                  fixedSize: const Size(48, 48),
                  side: BorderSide(color: context.palette.divider),
                ),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const SizedBox(width: 12),
              const Text(
                'Buscar dirección',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            cursorColor: AppColors.accent,
            onChanged: (value) {
              viewModel.onQueryChanged(value);
              setState(() {});
            },
            decoration: InputDecoration(
              hintText: '¿A dónde vas?',
              filled: true,
              fillColor: context.palette.surface,
              prefixIcon: const Icon(Icons.search_rounded),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: const BorderSide(color: AppColors.accent, width: 2),
              ),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar',
                      onPressed: () {
                        _controller.clear();
                        viewModel.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
        ),
        // Altura fija: si el indicador aparece y desaparece, el campo se
        // reconstruye y el teclado pierde letras.
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
          child: SizedBox(
            height: 2,
            child: state.loading && state.results.isNotEmpty
                ? LinearProgressIndicator(
                    minHeight: 2,
                    color: AppColors.accent,
                    backgroundColor: context.palette.accentSoft,
                  )
                : null,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              _PickOnMapRow(
                onTap: () => Navigator.of(
                  context,
                ).pop(const PlaceSearchResult.pickOnMap()),
              ),
              const SizedBox(height: 12),
              ..._body(context, state),
            ],
          ),
        ),
      ],
    );
    // Horizontal: contenido centrado con ancho máximo (si no, el campo y las
    // tarjetas se estiran por toda la pantalla).
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: landscape
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: content,
                ),
              )
            : content,
      ),
    );
  }

  List<Widget> _body(BuildContext context, PlaceSearchState state) {
    final query = state.query.trim();
    if (query.isNotEmpty && state.tooShort) {
      return [
        const _Hint(
          icon: Icons.keyboard_outlined,
          text:
              'Escribe al menos ${AppConfig.placeSearchMinChars} letras para buscar.',
        ),
      ];
    }
    final error = state.error;
    if (error != null) {
      return [_Hint(icon: Icons.cloud_off_rounded, text: error)];
    }
    final results = state.results;
    if (state.searched && results.isEmpty && !state.loading) {
      return [
        _Hint(
          icon: Icons.search_off_rounded,
          text:
              'No encontramos «$query». Prueba con una calle, un distrito o '
              'elige el punto en el mapa.',
        ),
      ];
    }
    if (results.isEmpty && state.loading) {
      return [
        SkeletonGroup(
          label: 'Buscando lugares',
          child: Column(
            children: [
              for (final (first, second) in skeletonWidths.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SkeletonRowCard(
                    leadingSize: 48,
                    leadingRadius: 8,
                    first: first,
                    second: second,
                    radius: 10,
                    padding: const EdgeInsets.all(14),
                    border: false,
                  ),
                ),
            ],
          ),
        ),
      ];
    }
    if (results.isEmpty) {
      return [
        const _Hint(
          icon: Icons.travel_explore_rounded,
          text: 'Escribe una calle, un distrito o un lugar conocido.',
        ),
      ];
    }
    return [
      for (final place in results)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _ResultCard(
            place: place,
            onTap: () =>
                Navigator.of(context).pop(PlaceSearchResult.place(place)),
          ),
        ),
    ];
  }
}

/// Fila punteada «Elegir el punto en el mapa».
class _PickOnMapRow extends StatelessWidget {
  const _PickOnMapRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(context.palette.accentSoft),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              children: [
                _ResultIcon(icon: Icons.push_pin_rounded, accent: true),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Elegir el punto en el mapa',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: context.palette.accentInk,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Mueve el mapa y marca tu destino',
                        style: TextStyle(color: context.palette.ink3),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.palette.accentInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter(this.fill);

  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    ).deflate(0.75);
    canvas.drawRRect(rrect, Paint()..color = fill);
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.fill != fill;
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.place, required this.onTap});

  final PlaceSuggestionDto place;
  final VoidCallback onTap;

  /// Ícono según el nombre del lugar.
  static IconData _iconFor(String title) {
    final t = title.toLowerCase();
    if (RegExp(r'estaci[oó]n|metro|paradero|terminal').hasMatch(t)) {
      return Icons.train_rounded;
    }
    if (RegExp(
      r'^(avenida|av\.|calle|jir[oó]n|jr\.|pasaje|carretera)',
    ).hasMatch(t)) {
      return Icons.signpost_rounded;
    }
    return Icons.place_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: context.palette.divider),
          ),
          child: Row(
            children: [
              _ResultIcon(icon: _iconFor(place.title)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (place.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        place.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: context.palette.ink3),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultIcon extends StatelessWidget {
  const _ResultIcon({required this.icon, this.accent = false});

  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: accent ? AppColors.accent : context.palette.accentSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        icon,
        size: 20,
        color: accent ? Colors.white : context.palette.accentInk,
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
      child: Column(
        children: [
          Icon(icon, size: 36, color: context.palette.ink3),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.ink2, fontSize: 15),
          ),
        ],
      ),
    );
  }
}
