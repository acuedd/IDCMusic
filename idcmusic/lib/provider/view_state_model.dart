import 'package:church_of_christ/config/net/api.dart';
import 'package:church_of_christ/provider/view_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class ViewStateModel with ChangeNotifier {
  bool _disposed = false;

  ViewState _viewState;

  ViewStateModel({ViewState? viewState}) : _viewState = viewState ?? ViewState.idle;

  ViewState get viewState => _viewState;

  set viewState(ViewState viewState) {
    _viewStateError = null;
    _viewState = viewState;
    notifyListeners();
  }

  ViewStateError? _viewStateError;

  ViewStateError? get viewStateError => _viewStateError;

  String? get errorMessage => _viewStateError?.message;

  bool get busy => viewState == ViewState.busy;
  bool get idle => viewState == ViewState.idle;
  bool get empty => viewState == ViewState.empty;
  bool get error => viewState == ViewState.error;
  bool get unAuthorized => viewState == ViewState.unAuthorized;

  void setIdle() => viewState = ViewState.idle;
  void setBusy() => viewState = ViewState.busy;
  void setEmpty() => viewState = ViewState.empty;

  void setUnAuthorized() {
    viewState = ViewState.unAuthorized;
    onUnAuthorizedException();
  }

  void onUnAuthorizedException() {}

  void setError(Object? e, StackTrace? stackTrace, {String? message}) {
    ErrorType errorType = ErrorType.defaultError;
    if (e is DioException) {
      final inner = e.error;
      if (inner is UnAuthorizedException) {
        setUnAuthorized();
        return;
      } else if (inner is NotSuccessException) {
        stackTrace = null;
        message = inner.error;
        e = inner;
      } else {
        errorType = ErrorType.networkError;
      }
    }
    viewState = ViewState.error;
    _viewStateError = ViewStateError(
      errorType,
      message: message,
      errorMessage: e.toString(),
    );
    printErrorStack(e, stackTrace);
  }

  void showErrorMessage(BuildContext context, {String? message}) {
    final err = viewStateError;
    if (err == null && message == null) return;
    final text = message ??
        (err!.isNetworkError ? 'No se pudo cargar, revisa tu conexión' : (err.message ?? ''));
    Future.microtask(() {
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
    });
  }

  @override
  String toString() => 'BaseModel{_viewState: $viewState, _viewStateError: $_viewStateError}';

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

void printErrorStack(Object? e, StackTrace? s) {
  debugPrint('''
<-----↓↓↓↓↓↓↓↓↓↓-----error-----↓↓↓↓↓↓↓↓↓↓----->
$e
<-----↑↑↑↑↑↑↑↑↑↑-----error-----↑↑↑↑↑↑↑↑↑↑----->''');
  if (s != null) {
    debugPrint('''
<-----↓↓↓↓↓↓↓↓↓↓-----trace-----↓↓↓↓↓↓↓↓↓↓----->
$s
<-----↑↑↑↑↑↑↑↑↑↑-----trace-----↑↑↑↑↑↑↑↑↑↑----->''');
  }
}
