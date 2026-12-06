import 'favorite_response_dto.dart';
import 'tmdb_movie_dto.dart';

/// 내 즐겨찾기 카드 = MovieLog 즐겨찾기 + movieId로 찾은 TMDB 영화 정보
/// movie가 null이면 그 영화 한 건의 TMDB 조회가 실패한 것입니다. (placeholder + 재조회)
class FavoriteListItem {
  const FavoriteListItem({
    required this.favorite,
    this.movie,
    this.errorMessage,
    this.isRetrying = false,
  });

  final FavoriteResponseDto favorite;
  final TmdbMovieDto? movie;
  final String? errorMessage;
  final bool isRetrying;

  bool get hasMovie => movie != null;
}
