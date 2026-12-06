import 'package:dio/dio.dart';

/// 실패 응답 body({ isSuccess, code, message, result })에서 code를 꺼냅니다.
/// 네트워크 오류처럼 body가 없으면 null입니다.
String? apiErrorCode(DioException error) {
  final data = error.response?.data;
  if (data is! Map<String, dynamic>) return null;
  final code = data['code'];
  return code is String ? code : null;
}

/// 실패 응답 body의 message (서버가 사용자에게 보여줄 수 있게 만든 문장)
String? apiErrorMessage(DioException error) {
  final data = error.response?.data;
  if (data is! Map<String, dynamic>) return null;
  final message = data['message'];
  return message is String ? message : null;
}

/// 보호 요청에서 토큰이 없음(2)·무효(3)·만료(4) → 현재 세션을 정리할 대상입니다.
/// 로그인 실패 AUTH401_1은 여기에 포함하지 않습니다. (로그인 Form 오류)
bool isSessionExpiredCode(String? code) =>
    code == 'AUTH401_2' || code == 'AUTH401_3' || code == 'AUTH401_4';
