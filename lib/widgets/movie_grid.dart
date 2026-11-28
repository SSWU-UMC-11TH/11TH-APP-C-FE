import 'package:flutter/material.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/widgets/movie_card.dart';

class MovieGrid extends StatelessWidget {
  final List<TmdbMovieDto> movies;
  final Map<int, String> genreNames;
  final Widget? footer; // 더 보기 / 재시도 / 끝

  const MovieGrid({
    super.key,
    required this.movies,
    this.genreNames = const {},
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 20,
              crossAxisSpacing: 16,
              childAspectRatio: 0.62,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final movie = movies[index];
                final genreLabel = movie.genreIds.isEmpty
                    ? null
                    : genreNames[movie.genreIds.first];
                return MovieCard(movie: movie, genreLabel: genreLabel);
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
