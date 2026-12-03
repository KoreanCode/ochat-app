class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiUnauthorizedException implements Exception {}

class ApiForbiddenException extends ApiException {
  const ApiForbiddenException(super.message);
}

class ApiConnectionException extends ApiException {
  const ApiConnectionException([
    super.message = '서버에 연결할 수 없습니다. 연결 상태를 확인하고 다시 시도해주세요.',
  ]);
}

class ApiCancelledException extends ApiException {
  const ApiCancelledException() : super('요청이 취소되었습니다.');
}

class AlreadyOnlineException implements Exception {
  const AlreadyOnlineException();
}
