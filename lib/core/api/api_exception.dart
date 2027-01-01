enum ApiService {
  solarEdge('SolarEdge'),
  foxEss('FoxESS');

  const ApiService(this.label);

  final String label;
}

/// Base type for every failure of the two cloud services.
///
/// Messages are shown to the user, so they are in Italian. They never carry URLs, bodies
/// or credentials.
sealed class ApiException implements Exception {
  const ApiException(this.service, this.message);

  final ApiService service;
  final String message;

  @override
  String toString() => '${service.label}: $message';
}

/// Wrong or expired credentials, or an account without access to the plant.
final class AuthApiException extends ApiException {
  const AuthApiException(super.service, super.message);
}

final class RateLimitApiException extends ApiException {
  const RateLimitApiException(ApiService service)
      : super(service, 'troppe richieste, riprova più tardi.');
}

/// The request never got an answer: offline, timeout, TLS failure.
final class NetworkApiException extends ApiException {
  const NetworkApiException(ApiService service) : super(service, 'servizio non raggiungibile.');
}

/// The service answered something this app does not understand.
final class ResponseApiException extends ApiException {
  const ResponseApiException(super.service, super.message);
}
