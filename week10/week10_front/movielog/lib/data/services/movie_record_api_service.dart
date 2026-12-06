import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/movie_record_models.dart';

/// [9주차 Challenge] 영화 기록 API(`POST /v8/movie-records`)를 호출한다.
///
/// 평점과 즐겨찾기를 서버가 한 트랜잭션으로 처리한다.
/// 둘 중 하나라도 실패하면 모두 저장되지 않는다.
/// (이미 즐겨찾기한 영화에 addToFavorites=true로 보내면 평점도 저장되지 않는다)
///
/// 보호용 MovieLog Dio(JWT Interceptor 포함)를 주입받아 사용한다.
class MovieRecordApiService {
  MovieRecordApiService(this._dio);

  final Dio _dio;

  /// 201, result에 `{ rating, favorite }`가 담긴다.
  Future<MovieRecordResult> createRecord(MovieRecordRequest request) async {
    final response = await _dio.post(
      '/v8/movie-records',
      data: request.toJson(),
    );
    final body = CommonResponse<MovieRecordResult>.fromJson(
      response.data as Map<String, dynamic>,
      MovieRecordResult.fromJson,
    );
    final result = body.result;
    if (result == null) throw StateError('영화 기록 result가 없습니다.');
    return result;
  }
}
