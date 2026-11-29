/// [9주차] 즐겨찾기 등록(`POST /v8/favorites`) result, 내 목록(`GET /v8/favorites`) result의 한 칸.
///
/// 제목·포스터는 없다. `movieId`로 TMDB 영화 정보를 가져와 합친다.
class FavoriteResponseDto {
  const FavoriteResponseDto({
    required this.favoriteId,
    required this.movieId,
    required this.createdAt,
  });

  factory FavoriteResponseDto.fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('FavoriteResponseDto must be a JSON object.');
    }
    return FavoriteResponseDto(
      favoriteId: (json['favoriteId'] as num).toInt(),
      movieId: (json['movieId'] as num).toInt(),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final int favoriteId;

  /// TMDB 영화 ID
  final int movieId;
  final DateTime createdAt;
}
