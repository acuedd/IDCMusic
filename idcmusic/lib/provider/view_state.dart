enum ViewState { idle, busy, empty, error, unAuthorized }

enum ErrorType { defaultError, networkError }

class ViewStateError {
  final ErrorType errorType;
  final String? message;
  final String? errorMessage;

  ViewStateError(ErrorType? errorType, {String? message, this.errorMessage})
      : errorType = errorType ?? ErrorType.defaultError,
        message = message ?? errorMessage;

  bool get isNetworkError => errorType == ErrorType.networkError;

  @override
  String toString() =>
      'ViewStateError{ errorType: $errorType, message: $message, errorMessage: $errorMessage }';
}

enum ConnectivityStatus { wifi, cellular, offline }
