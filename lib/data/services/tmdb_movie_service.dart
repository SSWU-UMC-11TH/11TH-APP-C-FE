import 'package:dio/dio.dart';

import '../models/tmdb_genre_dto.dart';
import '../models/tmdb_movie_dto.dart';
import '../models/tmdb_movie_page_dto.dart';

/// TMDB와 직접 통신하는 Service Layer.
/// HTTP 요청과 JSON → DTO 변환만 담당하고 결과를 저장하지 않습니다(stateless).
/// "인기 5개", "다음 page", "선택된 장르" 같은 화면 정책은 ViewModel이 관리합니다.
class TmdbMovieService {
  TmdbMovieService(this._dio);

  final Dio _dio;

  Future<TmdbMoviePageDto> fetchPopular({int page = 1}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/movie/popular',
      queryParameters: {'language': 'ko-KR', 'page': page},
    );
    return TmdbMoviePageDto.fromJson(response.data ?? const {});
  }

  Future<TmdbMoviePageDto> discoverMovies({
    required int page,
    int? genreId,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/discover/movie',
      queryParameters: {
        'language': 'ko-KR',
        'page': page,
        'sort_by': 'popularity.desc',
        'include_adult': false,
        'include_video': false,
        // "전체"(null)일 때는 with_genres를 보내지 않습니다.
        if (genreId != null) 'with_genres': genreId,
      },
    );
    return TmdbMoviePageDto.fromJson(response.data ?? const {});
  }

  /// TMDB Search Movie. 빈 검색어는 ViewModel에서 먼저 막아 호출하지 않습니다.
  Future<TmdbMoviePageDto> searchMovies({
    required int page,
    required String query,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/search/movie',
      queryParameters: {
        'query': query,
        'page': page,
        'language': 'ko-KR',
        'include_adult': false,
      },
    );
    return TmdbMoviePageDto.fromJson(response.data ?? const {});
  }

  Future<List<TmdbGenreDto>> fetchGenres() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/genre/movie/list',
      queryParameters: {'language': 'ko'},
    );
    final genres = response.data?['genres'] as List<dynamic>? ?? const [];
    return genres
        .map((item) => TmdbGenreDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// 영화 한 편 조회: 상세 화면 직접 진입, 내 즐겨찾기 카드의 제목·포스터 보충에 사용합니다.
  Future<TmdbMovieDto> fetchMovieDetail(int movieId) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/movie/$movieId',
      queryParameters: {'language': 'ko-KR'},
    );
    return TmdbMovieDto.fromJson(response.data ?? const {});
  }

  /// TMDB에 없는 영화(404)만 null로 바꾸고, 다른 네트워크 오류는 그대로 던집니다.
  Future<TmdbMovieDto?> findMovieById(int movieId) async {
    try {
      return await fetchMovieDetail(movieId);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }
}
