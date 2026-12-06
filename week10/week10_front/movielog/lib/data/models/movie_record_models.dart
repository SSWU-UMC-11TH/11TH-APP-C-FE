import 'favorite_response_dto.dart';
import 'rating_dto.dart';

/// [9주차 Challenge] `POST /v8/movie-records` 요청 body.
///
/// 평점·코멘트와 즐겨찾기를 한 번에 저장한다. memberId는 넣지 않는다(JWT로 구분).
class MovieRecordRequest {
  const MovieRecordRequest({
    required this.movieId,
    required this.score,
    this.comment,
    required this.addToFavorites,
  });

  /// TMDB 영화 ID
  final int movieId;

  /// 1~5 사이 정수
  final int score;
  final String? comment;

  /// 필수 boolean. false이면 응답의 favorite이 null인 것이 정상이다.
  final bool addToFavorites;

  /// comment는 선택 항목이라 비어 있으면 빈 문자열 대신 생략한다.
  Map<String, dynamic> toJson() => {
        'movieId': movieId,
        'score': score,
        if (comment != null && comment!.trim().isNotEmpty)
          'comment': comment!.trim(),
        'addToFavorites': addToFavorites,
      };
}

/// [9주차 Challenge] `POST /v8/movie-records` 응답의 `result`.
///
/// rating은 평점 등록과 같은 `RatingDto`, favorite은 `FavoriteResponseDto`를 재사용한다.
class MovieRecordResult {
  const MovieRecordResult({required this.rating, this.favorite});

  factory MovieRecordResult.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('MovieRecordResult must be a JSON object.');
    }
    final rating = json['rating'];
    if (rating is! Map<String, dynamic>) {
      throw const FormatException('rating must be a JSON object.');
    }
    final favorite = json['favorite'];
    return MovieRecordResult(
      rating: RatingDto.fromJson(rating),
      favorite: favorite == null ? null : FavoriteResponseDto.fromJson(favorite),
    );
  }

  final RatingDto rating;

  /// addToFavorites가 false였으면 null이다.
  final FavoriteResponseDto? favorite;
}
