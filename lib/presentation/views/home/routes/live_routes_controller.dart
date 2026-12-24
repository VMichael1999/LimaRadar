import 'package:flutter_riverpod/legacy.dart';

import '../../../../core/config/app_config.dart';
import '../../../../domain/errors/app_failure.dart';

class LiveRoutesState {
  const LiveRoutesState({
    this.liveIds = const {},
    this.checking = false,
    this.checked = false,
    this.failed = false,
  });

  /// Rutas con al menos un bus transmitiendo, con el mismo id que sus
  /// favoritas.
  final Set<String> liveIds;
  final bool checking;

  /// Ya terminó una revisión: las que no están en [liveIds] no tienen buses.
  final bool checked;

  /// El servicio dejó de responder a mitad de la revisión.
  final bool failed;
}

/// Averigua qué rutas de una lista tienen buses en vivo. Cómo se pregunta va en
/// [findLive]; aquí, cuándo se repite y qué pasa si falla.
abstract class LiveRoutesController<R> extends StateNotifier<LiveRoutesState> {
  LiveRoutesController({DateTime Function() now = DateTime.now})
    : _now = now,
      super(const LiveRoutesState());

  final DateTime Function() _now;
  DateTime? _lastCheck;

  /// Rutas de [routes] por las que vale la pena preguntar.
  List<R> candidates(List<R> routes) => routes;

  /// Ids de las [routes] con buses transmitiendo en [now]. Si el servicio
  /// falla lanza un [AppFailure].
  Future<Set<String>> findLive(List<R> routes, DateTime now);

  /// Revisa [routes]. No repite antes de `liveRoutesMaxAge`; con [force],
  /// antes de `liveRoutesMinGap`.
  Future<void> check(List<R> routes, {bool force = false}) async {
    final last = _lastCheck;
    if (state.checking) return;
    final gap = force ? AppConfig.liveRoutesMinGap : AppConfig.liveRoutesMaxAge;
    if (last != null && _now().difference(last) < gap) return;
    final asked = candidates(routes);
    if (asked.isEmpty) return;
    state = LiveRoutesState(
      liveIds: state.liveIds,
      checked: state.checked,
      checking: true,
    );
    final Set<String> live;
    try {
      live = await findLive(asked, _now());
    } on AppFailure {
      if (!mounted) return;
      // Un fallo no cambia lo que se sabía: se avisa y se deja lo anterior.
      state = LiveRoutesState(liveIds: state.liveIds, failed: true);
      return;
    }
    if (!mounted) return;
    _lastCheck = _now();
    state = LiveRoutesState(liveIds: live, checked: true);
  }
}
