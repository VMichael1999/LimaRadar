import 'package:flutter/material.dart';

import '../../../core/format/format.dart';
import '../../../domain/dto/bus_info_dto.dart';
import '../../../domain/dto/route_dto.dart';
import '../../../domain/rules/route_catalog.dart';
import '../../theme/app_theme.dart';
import 'bus_avatar.dart';
import 'bus_card.dart';
import 'bus_livery.dart';

/// Abre la ficha del bus como hoja inferior modal (o como diálogo al centro
/// con [open]`(centered: true)`) y la cierra cuando la selección desaparece.
///
/// La hoja va en el navegador raíz para tapar la barra de pestañas; se cierra
/// con la ✕, deslizándola hacia abajo o tocando el mapa oscurecido.
class BusSheetController {
  BuildContext? _sheetContext;
  bool _open = false;

  // La hoja se reconstruye durante su animación de salida, cuando el
  // `Future` ya terminó: por eso el estado va en [_open] y no en el contexto.
  bool get isOpen => _open;

  /// Muestra la hoja; [onClosed] corre cuando se cierra por cualquier vía.
  ///
  /// [centered]: diálogo en medio de la pantalla, para no apilar otra hoja
  /// sobre «Formas de llegar». El [builder] debe usar la ficha `floating`.
  Future<void> open(
    BuildContext context, {
    required WidgetBuilder builder,
    required VoidCallback onClosed,
    bool centered = false,
  }) async {
    if (_open) return;
    _open = true;
    Widget build(BuildContext sheetContext) {
      if (_open) _sheetContext = sheetContext;
      return builder(sheetContext);
    }

    if (centered) {
      await showDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierColor: Colors.black38,
        barrierLabel: 'Cerrar ficha del bus',
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: build(dialogContext),
          ),
        ),
      );
    } else {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        barrierColor: Colors.black26,
        barrierLabel: 'Cerrar ficha del bus',
        builder: build,
      );
    }
    _open = false;
    _sheetContext = null;
    onClosed();
  }

  /// Cierra la hoja si está abierta.
  void close() {
    final sheet = _sheetContext;
    if (_open && sheet != null && sheet.mounted) Navigator.of(sheet).pop();
  }
}

/// Ficha de un bus del mapa ([BusCard] con sus datos).
class BusModal extends StatelessWidget {
  const BusModal({
    super.key,
    required this.bus,
    required this.distanceMeters,
    required this.onClose,
    this.route,
    this.onShowRoute,
    this.floating = false,
  });

  final BusInfoDto bus;
  final double? distanceMeters;
  final VoidCallback onClose;

  /// Ruta del catálogo del bus, para el título y el origen y destino;
  /// `null` mientras no se conoce.
  final RouteDto? route;

  /// «Ver recorrido de la ruta»; `null` oculta el botón.
  final VoidCallback? onShowRoute;

  /// Tarjeta flotante con las cuatro esquinas redondeadas, sin asa.
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final side = bus.side.trim().toUpperCase();
    final code = bus.routeCode.isNotEmpty ? bus.routeCode : route?.name;
    final title = route?.companyLabel ?? bus.companyName ?? 'Bus en vivo';
    final direction = busDirectionLabel(side, route);
    return BusCard(
      code: code,
      title: title,
      subtitle: direction,
      side: side,
      avatar: SideBusAvatar(
        livery: BusLivery.forCompany(bus.companyId),
        width: BusCard.avatarWidth,
        height: BusCard.avatarHeight,
        fit: BoxFit.cover,
      ),
      name: bus.plate,
      nameSemantics: 'Placa ${bus.plate}',
      report: bus.reportedAt,
      distanceMeters: distanceMeters,
      facts: [
        if (bus.speed case final speed? when !speed.isNaN) formatSpeed(speed),
        if (bus.seats case final seats?) '$seats asientos',
        if (bus.fleetNumber case final fleetNumber?) 'Padrón $fleetNumber',
      ],
      onClose: onClose,
      onShowRoute: onShowRoute,
      floating: floating,
    );
  }
}

/// «Vuelta · Los Faroles → Plaza Naranja» según el lado del bus (A = ida, B =
/// vuelta). Sin la ruta o sin origen y destino queda solo el
/// sentido; sin un lado válido, `null`.
String? busDirectionLabel(String side, RouteDto? route) {
  if (side != 'A' && side != 'B') return null;
  final name = sideName(side);
  final ends = splitEndpoints(route?.endpoints);
  if (ends == null) return name;
  return side == 'A'
      ? '$name · ${ends.from} → ${ends.to}'
      : '$name · ${ends.to} → ${ends.from}';
}

/// Nombre del sentido: lado A = ida, lado B = vuelta.
String sideName(String? side) => side == 'B' ? 'Vuelta' : 'Ida';

/// Avatar redondo con el código de la ruta.
class RouteAvatar extends StatelessWidget {
  const RouteAvatar({
    super.key,
    required this.code,
    this.size = 48,
    this.onRed = false,
  });

  final String code;
  final double size;

  /// Sobre la cabecera roja: fondo blanco y texto rojo.
  final bool onRed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: onRed ? Colors.white : context.palette.accentSoft,
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          code,
          maxLines: 1,
          style: TextStyle(
            color: onRed ? AppColors.accent : context.palette.accentInk,
            fontSize: size * 0.36,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
