import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/token_storage.dart';
import 'auth_interceptor.dart';

/// 워크북 자체 백엔드 전용 Dio Client.
/// TMDB Client와 baseUrl·Authorization이 다르므로 절대 하나로 합치지 않습니다.
BaseOptions _movieLogOptions() {
  return BaseOptions(
    baseUrl: 'https://workbook.devnoco.com',
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
    headers: {'accept': 'application/json'},
  );
}

/// 공개 요청용: 로그인, 회원가입·중복 체크, 유저별 평점 조회 / AuthInterceptor 없음
Dio createMovieLogClient() {
  final dio = Dio(_movieLogOptions());
  if (kDebugMode) dio.interceptors.add(_SafeLogInterceptor('public'));
  return dio;
}

/// 보호 요청용: 내 정보, 평점 등록·수정·삭제 / AuthInterceptor 등록
Dio createAuthMovieLogClient(TokenStorage storage) {
  final dio = Dio(_movieLogOptions());
  dio.interceptors.add(AuthInterceptor(storage));
  if (kDebugMode) dio.interceptors.add(_SafeLogInterceptor('auth'));
  return dio;
}

/// debug 모드 확인용 로그. Method·path·status·code만 출력합니다.
/// 요청 body(비밀번호)·응답 body(accessToken)·Authorization Header는 절대 출력하지 않습니다.
class _SafeLogInterceptor extends Interceptor {
  _SafeLogInterceptor(this._client);

  final String _client;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final hasBearer = options.headers.containsKey('Authorization');
    debugPrint(
      '[MovieLog API][$_client] → ${options.method} ${options.uri.path}'
      '${hasBearer ? ' (Bearer ***)' : ''}',
    );
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint(
      '[MovieLog API][$_client] ← ${response.statusCode} '
      '${response.requestOptions.method} ${response.requestOptions.uri.path}'
      '${_codeOf(response.data)}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      '[MovieLog API][$_client] ✕ ${err.response?.statusCode ?? err.type.name} '
      '${err.requestOptions.method} ${err.requestOptions.uri.path}'
      '${_codeOf(err.response?.data)}',
    );
    handler.next(err);
  }

  static String _codeOf(Object? data) {
    if (data is Map<String, dynamic> && data['code'] is String) {
      return ' code=${data['code']}';
    }
    return '';
  }
}
