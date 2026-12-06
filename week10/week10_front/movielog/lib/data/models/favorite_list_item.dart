import 'favorite_response_dto.dart';
import 'tmdb_movie_dto.dart';

/// [9주차] 내 즐겨찾기 목록의 카드 한 장.
///
/// MovieLog 즐겨찾기([favorite])와 TMDB 영화 정보([movie])를 movieId로 합친 결과다.
/// 영화 정보를 가져오지 못한 카드는 [movie]가 null이고 [errorMessage]가 채워진다.
class FavoriteListItem {
  const FavoriteListItem({
    required this.favorite,
    this.movie,
    this.errorMessage,
  });

  final FavoriteResponseDto favorite;
  final TmdbMovieDto? movie;
  final String? errorMessage;

  bool get hasMovie => movie != null;
}
