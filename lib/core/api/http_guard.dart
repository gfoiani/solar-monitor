import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

const _requestTimeout = Duration(seconds: 20);

/// Sends [request] and turns every transport failure into a [NetworkApiException].
Future<http.Response> sendGuarded(ApiService service, http.Client client, http.Request request) async {
  try {
    final streamed = await client.send(request).timeout(_requestTimeout);
    return await http.Response.fromStream(streamed).timeout(_requestTimeout);
  } on http.ClientException {
    throw NetworkApiException(service);
  } on IOException {
    throw NetworkApiException(service);
  } on TimeoutException {
    throw NetworkApiException(service);
  } on FormatException {
    // An invalid header. The original message quotes its value, which may be a secret.
    throw ResponseApiException(service, ApiFailure.invalidRequest);
  }
}

/// Throws for any status other than 2xx, and [onDenied] for 401 and 403.
void checkStatus(ApiService service, http.Response response, {required ApiException onDenied}) {
  final status = response.statusCode;
  if (status >= 200 && status < 300) return;
  throw switch (status) {
    401 || 403 => onDenied,
    429 => RateLimitApiException(service),
    _ => ResponseApiException(service, ApiFailure.httpStatus, code: status),
  };
}

Map<String, dynamic> decodeObject(ApiService service, http.Response response) {
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
  } on FormatException {
    // Reported below, together with valid JSON of the wrong shape.
  }
  throw ResponseApiException(service, ApiFailure.unrecognizedAnswer);
}

/// For an answer worth having but not needed: null when it cannot be had.
Future<T?> orNull<T extends Object>(Future<T?> answer) async {
  try {
    return await answer;
  } on ApiException {
    return null;
  }
}
