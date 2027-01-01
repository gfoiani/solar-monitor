enum ApiService {
  solarEdge('SolarEdge'),
  foxEss('FoxESS');

  const ApiService(this.label);

  final String label;
}

/// What went wrong. The screens turn it into a sentence in the language of the user; the
/// [description] is for the command line and for who reads the code.
enum ApiFailure {
  wrongLogin('wrong email or password'),

  /// For every attempt after a refusal: nothing is sent any more.
  refusedBefore('login already refused, not sent again'),
  noAccess('the account cannot read this plant'),
  invalidKey('API key invalid or expired'),
  loginRefused('login refused by the service'),

  /// The login page changed, or asks for something more, like a code.
  unexpectedLoginPage('unexpected login page'),
  tooManyRequests('too many requests'),

  /// Offline, timeout, TLS failure.
  unreachable('service unreachable'),
  invalidRequest('invalid request'),
  unrecognizedAnswer('unrecognized answer'),
  httpStatus('service error, HTTP status'),
  errorCode('service error, code'),
  noData('no data sent'),
  noInverter('no inverter in this account');

  const ApiFailure(this.description);

  final String description;
}

/// Base type for every failure of the two cloud services. It never carries URLs, bodies
/// or credentials.
sealed class ApiException implements Exception {
  const ApiException(this.service, this.failure, {this.code});

  final ApiService service;
  final ApiFailure failure;

  /// The number that the service gave to the error, if any.
  final int? code;

  /// In English, for developers: see `describeApiFailure` for the users.
  @override
  String toString() => '${service.label}: ${[failure.description, ?code].join(' ')}';
}

/// Wrong or expired credentials, or an account without access to the plant.
final class AuthApiException extends ApiException {
  const AuthApiException(super.service, super.failure);
}

final class RateLimitApiException extends ApiException {
  const RateLimitApiException(ApiService service) : super(service, ApiFailure.tooManyRequests);
}

/// The request never got an answer.
final class NetworkApiException extends ApiException {
  const NetworkApiException(ApiService service) : super(service, ApiFailure.unreachable);
}

/// The service answered something this app does not understand.
final class ResponseApiException extends ApiException {
  const ResponseApiException(super.service, super.failure, {super.code});
}
