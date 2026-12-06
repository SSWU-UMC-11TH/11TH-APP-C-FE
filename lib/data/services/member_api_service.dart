import 'package:dio/dio.dart';

import '../models/member_info.dart';

/// 내 정보 API. 보호용 Client(AuthInterceptor 등록)를 사용합니다.
/// URL에 memberId가 없고, 누구인지는 Authorization Header의 토큰이 알려줍니다.
class MemberApiService {
  MemberApiService(this._authDio);

  final Dio _authDio;

  /// GET /v8/members/me
  Future<MemberInfo> fetchMe() async {
    final response = await _authDio.get('/v8/members/me');
    return parseMemberInfo(response.data);
  }

  /// PATCH /v8/members/me → 수정된 내 정보
  Future<MemberInfo> updateNickname(String nickname) async {
    final response = await _authDio.patch(
      '/v8/members/me',
      data: {'nickname': nickname},
    );
    return parseMemberInfo(response.data);
  }
}
