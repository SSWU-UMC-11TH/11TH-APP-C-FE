import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/rating_dto.dart';
import '../models/rating_request.dart';

/// v7 등록·수정 result(Rating 객체) 파서
RatingDto parseRatingResult(Object? data) {
  if (data is! Map<String, dynamic>) {
    throw StateError('평점 응답 형식이 올바르지 않습니다.');
  }
  final common = CommonResponse<RatingDto>.fromJson(
    data,
    (value) => RatingDto.fromJson(value as Map<String, dynamic>),
  );
  final rating = common.result;
  if (rating == null) throw StateError('평점 result가 없습니다.');
  return rating;
}

/// 공개 유저별 평점 조회는 공통 형식 없이 배열을 그대로 반환합니다.
List<RatingDto> parseRatingList(Object? data) {
  if (data is! List) throw StateError('평점 목록 응답은 배열이어야 합니다.');
  return data
      .map((value) => RatingDto.fromJson(value as Map<String, dynamic>))
      .toList();
}

/// v7 평점 API.
/// - 유저별 평점 조회(공개)는 공개용 Client → 토큰이 붙지 않습니다.
/// - 등록·수정·삭제(보호)는 보호용 Client → AuthInterceptor가 Bearer를 붙입니다.
/// 어떤 Client로 보낼지는 Service가 정하므로 ViewModel은 Dio를 모릅니다.
class RatingApiService {
  RatingApiService(this._publicDio, this._authDio);

  final Dio _publicDio;
  final Dio _authDio;

  /// GET /v8/members/{memberId}/ratings (공개)
  /// v7 로그인·내 정보 응답에는 memberId가 없어서, 현재 앱의 "내 평점" 화면은 이 API를 쓰지 않습니다.
  Future<List<RatingDto>> fetchMemberRatings(int memberId) async {
    final response = await _publicDio.get('/v8/members/$memberId/ratings');
    return parseRatingList(response.data);
  }

  /// POST /v8/ratings → 201 + result Rating (body에 memberId 없음)
  Future<RatingDto> createRating(CreateRatingRequest request) async {
    final response = await _authDio.post('/v8/ratings', data: request.toJson());
    return parseRatingResult(response.data);
  }

  /// PATCH /v8/ratings/{ratingId} → 200 + result Rating
  /// 부분 수정이 아니라 전체 교체입니다. comment를 빼면 기존 후기가 null로 덮이므로
  /// score·comment를 항상 함께 보냅니다.
  Future<RatingDto> updateRating({
    required int ratingId,
    required int score,
    String? comment,
  }) async {
    final response = await _authDio.patch(
      '/v8/ratings/$ratingId',
      data: {'score': score, 'comment': comment},
    );
    return parseRatingResult(response.data);
  }

  /// DELETE /v8/ratings/{ratingId} → 200 + result null (v6의 204가 아닙니다)
  Future<void> deleteRating(int ratingId) async {
    final response = await _authDio.delete('/v8/ratings/$ratingId');
    if (response.statusCode != 200) {
      throw StateError('예상하지 못한 삭제 응답: ${response.statusCode}');
    }
  }
}
