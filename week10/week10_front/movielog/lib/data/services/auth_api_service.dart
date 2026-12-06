import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/login_models.dart';

/// [8주차] 로그인 API. 토큰이 필요 없는 요청이므로 공개 Client를 받는다.
/// [9주차] path를 /v8로 바꿨다.
class AuthApiService {
  AuthApiService(this._dio);

  final Dio _dio;

  /// 이메일·비밀번호가 틀리면 `AUTH401_1`이 DioException으로 전달된다.
  Future<LoginResult> login(LoginRequest request) async {
    final response = await _dio.post('/v8/auth/login', data: request.toJson());
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw StateError('로그인 응답 형식이 올바르지 않습니다.');
    }
    final common = CommonResponse<LoginResult>.fromJson(
      data,
      (value) => LoginResult.fromJson(value as Map<String, dynamic>),
    );
    final result = common.result;
    if (result == null) throw StateError('로그인 result가 없습니다.');
    return result;
  }
}
