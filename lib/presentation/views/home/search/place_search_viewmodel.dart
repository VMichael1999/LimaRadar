import 'dart:async';

import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/geo/geo_utils.dart';
import '../../../../domain/dto/place_suggestion_dto.dart';
import '../../../../domain/errors/app_failure.dart';
import '../../../../domain/usecase/reverse_geocode_usecase.dart';
import '../../../../domain/usecase/search_places_usecase.dart';

// ── Búsqueda por texto ───────────────────────────────────────────────

class PlaceSearchState {
  const PlaceSearchState({
    this.query = '',
    this.loading = false,
    this.results = const [],
    this.error,
    this.searched = false,
  });

  final String query;
  final bool loading;
  final List<PlaceSuggestionDto> results;
  final String? error;

  /// Ya hubo al menos una respuesta para el texto actual.
  final bool searched;

  bool get tooShort => query.trim().length < AppConfig.placeSearchMinChars;

  PlaceSearchState copyWith({
    String? query,
    bool? loading,
    List<PlaceSuggestionDto>? results,
    String? error,
    bool clearError = false,
    bool? searched,
  }) {
    return PlaceSearchState(
      query: query ?? this.query,
      loading: loading ?? this.loading,
      results: results ?? this.results,
      error: clearError ? null : (error ?? this.error),
      searched: searched ?? this.searched,
    );
  }
}

class PlaceSearchViewModel extends StateNotifier<PlaceSearchState> {
  PlaceSearchViewModel({
    required SearchPlacesUseCase searchPlaces,
    this.debounce = AppConfig.placeSearchDebounce,
  }) : _searchPlaces = searchPlaces,
       super(const PlaceSearchState());

  final SearchPlacesUseCase _searchPlaces;
  final Duration debounce;
  Timer? _debounce;
  int _generation = 0;

  void onQueryChanged(String query) {
    _debounce?.cancel();
    _generation++;
    final trimmed = query.trim();
    if (trimmed.length < AppConfig.placeSearchMinChars) {
      state = PlaceSearchState(query: query);
      return;
    }
    state = state.copyWith(query: query, loading: true, clearError: true);
    final generation = _generation;
    _debounce = Timer(debounce, () => _run(trimmed, generation));
  }

  void clear() => onQueryChanged('');

  Future<void> _run(String query, int generation) async {
    try {
      final results = await _searchPlaces(query);
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        loading: false,
        results: results,
        searched: true,
        clearError: true,
      );
    } on AppFailure catch (failure) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        loading: false,
        results: const [],
        searched: true,
        error: failure is UnavailableFailure
            ? 'La búsqueda no está disponible por unos minutos.'
            : 'No pudimos buscar ahora. Revisa tu conexión.',
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

// ── Pin → dirección ──────────────────────────────────────────────────

class PlaceAddressState {
  const PlaceAddressState({
    this.point,
    this.loading = false,
    this.label,
    this.unavailable = false,
  });

  final LatLng? point;
  final bool loading;

  /// Dirección resuelta; `null` = mostrar coordenadas.
  final String? label;

  /// No se pudo resolver .
  final bool unavailable;

  String get displayLabel {
    final text = label;
    if (text != null) return text;
    final p = point;
    if (p == null) return '';
    return '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';
  }
}

class PlaceAddressViewModel extends StateNotifier<PlaceAddressState> {
  PlaceAddressViewModel({
    required ReverseGeocodeUseCase reverseGeocode,
    this.debounce = AppConfig.reverseGeocodeDebounce,
  }) : _reverseGeocode = reverseGeocode,
       super(const PlaceAddressState());

  final ReverseGeocodeUseCase _reverseGeocode;
  final Duration debounce;
  Timer? _debounce;
  LatLng? _resolvedPoint;
  int _generation = 0;

  /// Fija un punto con su nombre ya conocido (elegido en la búsqueda).
  void setKnown(LatLng point, String label) {
    _debounce?.cancel();
    _generation++;
    _resolvedPoint = point;
    state = PlaceAddressState(point: point, label: label);
  }

  /// El pin se movió: pide la dirección solo si se movió > 20 m.
  void onPinMoved(LatLng point) {
    final last = _resolvedPoint;
    if (last != null &&
        distanceMeters(last, point) <= AppConfig.reverseGeocodeMinMoveMeters) {
      return;
    }
    _debounce?.cancel();
    final generation = ++_generation;
    state = PlaceAddressState(point: point, loading: true);
    _debounce = Timer(debounce, () => _resolve(point, generation));
  }

  void reset() {
    _debounce?.cancel();
    _generation++;
    _resolvedPoint = null;
    state = const PlaceAddressState();
  }

  Future<void> _resolve(LatLng point, int generation) async {
    try {
      final place = await _reverseGeocode(point.latitude, point.longitude);
      if (!mounted || generation != _generation) return;
      _resolvedPoint = point;
      state = PlaceAddressState(point: point, label: place?.displayName);
    } on AppFailure {
      if (!mounted || generation != _generation) return;
      state = PlaceAddressState(point: point, unavailable: true);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
