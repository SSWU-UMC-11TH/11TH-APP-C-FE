import 'package:flutter/material.dart';

import '../data/models/tmdb_movie_dto.dart';
import 'movie_card.dart';

/// 영화 목록을 2열 Grid로 보여줍니다.
/// [footer]가 있으면 카드 목록 아래에 붙입니다. (더 보기·재시도·끝 안내)
class MovieGrid extends StatelessWidget {
  const MovieGrid({
    super.key,
    required this.movies,
    this.footer,
    this.onOpenMovie,
  });

  final List<TmdbMovieDto> movies;
  final Widget? footer;

  /// null이면 MovieCard 기본 동작(상세로 push)
  final void Function(TmdbMovieDto movie)? onOpenMovie;

  @override
  Widget build(BuildContext context) {
    final open = onOpenMovie;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverGrid.builder(
            itemCount: movies.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio: 0.55,
            ),
            itemBuilder: (context, index) {
              final movie = movies[index];
              return MovieCard(
                movie: movie,
                onTap: open == null ? null : () => open(movie),
              );
            },
          ),
        ),
        SliverToBoxAdapter(child: footer ?? const SizedBox(height: 16)),
      ],
    );
  }
}
