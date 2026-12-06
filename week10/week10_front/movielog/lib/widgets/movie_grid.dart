import 'package:flutter/material.dart';

import '../data/models/tmdb_movie_dto.dart';
import 'movie_card.dart';

/// 영화 Grid와 Loading Skeleton이 같은 배치를 쓰도록 공유하는 값.
const SliverGridDelegateWithFixedCrossAxisCount movieGridDelegate =
    SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 2,
  crossAxisSpacing: 12,
  mainAxisSpacing: 20,
  childAspectRatio: 0.58,
);

const EdgeInsets movieGridPadding = EdgeInsets.fromLTRB(16, 8, 16, 24);

/// [Success] 한 줄에 2개씩 보여주는 영화 Grid.
///
/// [9주차] 카드 목록 아래에 "더 보기" footer를 붙일 수 있도록
/// GridView.builder 대신 CustomScrollView(SliverGrid + footer)로 그린다.
/// 카드는 지금도 화면에 보이는 만큼만 만들어진다(SliverChildBuilderDelegate).
class MovieGrid extends StatelessWidget {
  const MovieGrid({
    super.key,
    required this.movies,
    this.genreNames = const {},
    this.footer,
    this.controller,
    this.onMovieTap,
  });

  final List<TmdbMovieDto> movies;

  /// 장르 id → 이름. Genre API 결과로 만든다.
  final Map<int, String> genreNames;

  /// [9주차] 카드 목록 아래에 붙는 위젯. (더 보기·재시도·끝 안내)
  final Widget? footer;

  /// [9주차 Challenge] 무한 스크롤이 스크롤 위치를 확인할 때 쓴다.
  final ScrollController? controller;

  /// [9주차] 카드를 눌렀을 때 할 일. null이면 MovieCard가 영화 상세로 이동한다.
  final ValueChanged<TmdbMovieDto>? onMovieTap;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    final onMovieTap = this.onMovieTap;

    return CustomScrollView(
      controller: controller,
      // 영화가 적어도 당겨서 새로고침이 되도록 항상 스크롤 가능하게 둔다.
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: movieGridPadding,
          sliver: SliverGrid(
            gridDelegate: movieGridDelegate,
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final movie = movies[index];
                final firstGenreId =
                    movie.genreIds.isEmpty ? null : movie.genreIds.first;

                return MovieCard(
                  movie: movie,
                  genreName: genreNames[firstGenreId],
                  onTap: onMovieTap == null ? null : () => onMovieTap(movie),
                );
              },
              childCount: movies.length,
            ),
          ),
        ),
        if (footer != null) SliverToBoxAdapter(child: footer),
      ],
    );
  }
}
