import 'tmdb_movie_dto.dart';

/// Popular·Discover·Search의 페이지 응답.
///
/// 영화 배열과 함께 `page`, `total_pages`를 보관해야 다음 페이지를
/// 요청할 수 있는지(더 보기의 종료 조건)를 판단할 수 있다.
class TmdbMoviePageDto {
  const TmdbMoviePageDto({
    required this.page,
    required this.results,
    required this.totalPages,
    required this.totalResults,
  });

  final int page;
  final List<TmdbMovieDto> results;
  final int totalPages;

  /// 전체 탐색 결과 개수. 이만큼 내려받는다는 뜻은 아니다.
  final int totalResults;

  factory TmdbMoviePageDto.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'] as List<dynamic>? ?? const [];

    return TmdbMoviePageDto(
      page: (json['page'] as num).toInt(),
      results: rawResults
          .map(
            (item) => TmdbMovieDto.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      totalPages: (json['total_pages'] as num).toInt(),
      totalResults: (json['total_results'] as num).toInt(),
    );
  }
}
