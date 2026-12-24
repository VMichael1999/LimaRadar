/// Errores que la UI sabe mostrar.
sealed class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// El servicio respondió, pero con error.
class BackendFailure extends AppFailure {
  const BackendFailure(super.message);
}

/// Sin red, tiempo agotado o conexión rechazada.
class NetworkFailure extends AppFailure {
  const NetworkFailure([super.message = 'Sin conexión con el servicio.']);
}

/// Función no disponible por ahora.
class UnavailableFailure extends AppFailure {
  const UnavailableFailure([super.message = 'Función no disponible ahora.']);
}
