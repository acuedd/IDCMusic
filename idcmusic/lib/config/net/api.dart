/// Excepciones y tipos de respuesta compartidos por la capa de red.
abstract class BaseResponseData {
  int code = 0;
  String? error;
  dynamic data;

  bool get success;

  BaseResponseData({this.code = 0, this.error, this.data});

  @override
  String toString() => 'BaseRespData{code: $code, message: $error, data: $data}';
}

class NotSuccessException implements Exception {
  final String? error;

  NotSuccessException(this.error);

  NotSuccessException.fromRespData(BaseResponseData respData) : error = respData.error;

  @override
  String toString() => 'NotExpectedException{respData: $error}';
}

class UnAuthorizedException implements Exception {
  const UnAuthorizedException();

  @override
  String toString() => 'UnAuthorizedException';
}
