import 'dart:async';

import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../domain/dto/route_eta_dto.dart';
import '../../../../domain/errors/app_failure.dart';
import '../../../../domain/rules/trip_options.dart';
import '../../../../domain/usecase/plan_trip_usecase.dart';

enum TripPlanStatus { idle, loading, ready, empty, error }

class TripPlanState {
  const TripPlanState({
    this.status = TripPlanStatus.idle,
    this.from,
    this.to,
    this.toLabel,
    this.options = const [],
    this.selected = 0,
    this.etas = const {},
    this.loadingEtas = const {},
    this.error,
  });

  final TripPlanStatus status;
  final LatLng? from;
  final LatLng? to;
  final String? toLabel;
  final List<TripOption> options;

  /// Índice de la opción que se dibuja en el mapa.
  final int selected;

  /// Próximo bus del primer tramo de cada opción (`null` = sin datos).
  final Map<int, RouteEtaDto?> etas;
  final Set<int> loadingEtas;
  final String? error;

  bool get isOpen => status != TripPlanStatus.idle;

  TripOption? get selectedOption =>
      selected < options.length ? options[selected] : null;

  TripPlanState copyWith({
    TripPlanStatus? status,
    LatLng? from,
    LatLng? to,
    String? toLabel,
    List<TripOption>? options,
    int? selected,
    Map<int, RouteEtaDto?>? etas,
    Set<int>? loadingEtas,
    String? error,
    bool clearError = false,
  }) {
    return TripPlanState(
      status: status ?? this.status,
      from: from ?? this.from,
      to: to ?? this.to,
      toLabel: toLabel ?? this.toLabel,
      options: options ?? this.options,
      selected: selected ?? this.selected,
      etas: etas ?? this.etas,
      loadingEtas: loadingEtas ?? this.loadingEtas,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// «¿A dónde vas?» → formas de llegar, la elegida en el mapa y la
/// próxima unidad de su primer bus.
class TripPlanViewModel extends StateNotifier<TripPlanState> {
  TripPlanViewModel({
    required PlanTripUseCase planTrip,
    required GetLegEtaUseCase getLegEta,
  }) : _planTrip = planTrip,
       _getLegEta = getLegEta,
       super(const TripPlanState());

  final PlanTripUseCase _planTrip;
  final GetLegEtaUseCase _getLegEta;

  /// Descarta respuestas de una búsqueda anterior.
  int _generation = 0;

  Future<void> plan({
    required LatLng from,
    required LatLng to,
    String? toLabel,
  }) async {
    final generation = ++_generation;
    state = TripPlanState(
      status: TripPlanStatus.loading,
      from: from,
      to: to,
      toLabel: toLabel,
    );
    try {
      final options = await _planTrip(from: from, to: to);
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        status: options.isEmpty ? TripPlanStatus.empty : TripPlanStatus.ready,
        options: options,
        selected: 0,
      );
      if (options.isNotEmpty) unawaited(_loadEta(0, generation));
    } on AppFailure catch (failure) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        status: TripPlanStatus.error,
        error: failure is NetworkFailure
            ? 'Sin conexión. Revisa tu internet e inténtalo otra vez.'
            : 'No pudimos calcular las formas de llegar.',
      );
    }
  }

  Future<void> retry() async {
    final from = state.from;
    final to = state.to;
    if (from == null || to == null) return;
    await plan(from: from, to: to, toLabel: state.toLabel);
  }

  void select(int index) {
    if (index < 0 || index >= state.options.length) return;
    state = state.copyWith(selected: index);
    unawaited(_loadEta(index, _generation));
  }

  void close() {
    _generation++;
    state = const TripPlanState();
  }

  Future<void> _loadEta(int index, int generation) async {
    if (state.etas.containsKey(index) || state.loadingEtas.contains(index)) {
      return;
    }
    final option = state.options[index];
    if (option.walkOnly) return;
    state = state.copyWith(loadingEtas: {...state.loadingEtas, index});
    RouteEtaDto? eta;
    try {
      eta = await _getLegEta(option.busLegs.first);
    } catch (_) {
      eta = null;
    }
    if (!mounted || generation != _generation) return;
    state = state.copyWith(
      etas: {...state.etas, index: eta},
      loadingEtas: {...state.loadingEtas}..remove(index),
    );
  }
}
