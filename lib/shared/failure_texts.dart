import '../core/api/api_exception.dart';
import '../core/data/key_value_store.dart';
import '../l10n/app_localizations.dart';

/// What a failure of a service means for the user, after the name of the service.
String describeApiFailure(ApiException error, AppLocalizations texts) {
  final code = error.code;
  return texts.serviceSays(error.service.label, switch (error.failure) {
    ApiFailure.wrongLogin => texts.failureWrongLogin,
    ApiFailure.refusedBefore => texts.failureRefusedBefore,
    ApiFailure.noAccess => texts.failureNoAccess,
    ApiFailure.invalidKey => texts.failureInvalidKey,
    ApiFailure.loginRefused => texts.failureLoginRefused,
    ApiFailure.unexpectedLoginPage => texts.failureLoginPage,
    ApiFailure.tooManyRequests => texts.failureTooMany,
    ApiFailure.unreachable => texts.failureUnreachable,
    ApiFailure.invalidRequest => texts.failureInvalidRequest,
    ApiFailure.unrecognizedAnswer => texts.failureUnrecognized,
    ApiFailure.httpStatus => texts.failureHttp('$code'),
    ApiFailure.errorCode => code == null ? texts.failureNoCode : texts.failureCode('$code'),
    ApiFailure.noData => texts.failureNoData,
    ApiFailure.noInverter => texts.failureNoInverter,
  });
}

String describeStorageFailure(StorageException error, AppLocalizations texts) =>
    error.isBeyondRepair ? texts.storageBeyondRepair : texts.storageFailure;
