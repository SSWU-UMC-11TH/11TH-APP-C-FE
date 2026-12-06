import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_genre_dto.dart';
import '../theme/app_colors.dart';
import '../view_models/load_phase.dart';
import '../view_models/movie_list_view_model.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movie_list_states.dart';
import '../widgets/movie_page_footer.dart';

/// View: ViewModel의 상태를 그리기만 하고, 사용자 입력은 ViewModel 메서드로 전달합니다.
/// 9주차: 장르는 MovieListViewModel, 영화 목록(첫 page + 더 보기)은 PagedMoviesViewModel이 담당합니다.
class MovieListScreen extends StatelessWidget {
  const MovieListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '영화',
        actions: [
          // 검색 화면(/movies/search)은 NavigationBar 없이 위에 쌓입니다.
          IconButton(
            onPressed: () => context.push('/movies/search'),
            icon: const Icon(Icons.search),
            color: AppColors.primary,
            tooltip: '영화 검색',
          ),
        ],
      ),
      body: Column(
        children: [
          Consumer<MovieListViewModel>(
            builder: (context, viewModel, child) => GenreChipBar(
              genres: viewModel.genres,
              selectedGenreId: viewModel.selectedGenreId,
              // 요청 중에도 장르를 바꿀 수 있습니다.
              // 이전 장르의 늦은 응답은 PagedMoviesViewModel의 generation이 버립니다.
              enabled: true,
              onSelected: (genreId) =>
                  context.read<MovieListViewModel>().selectGenre(genreId),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Consumer<PagedMoviesViewModel>(
              builder: (context, paged, child) {
                return switch (paged.phase) {
                  LoadPhase.idle || LoadPhase.loading => const MovieListLoading(),
                  LoadPhase.error => MovieListError(
                      message: paged.errorMessage,
                      onRetry: () => context.read<MovieListViewModel>().retry(),
                    ),
                  LoadPhase.empty => const MovieListEmpty(),
                  LoadPhase.ready => MovieGrid(
                      movies: paged.movies,
                      footer: MoviePageFooter(vm: paged),
                    ),
                };
              },
            ),
          ),
        ],
      ),
    );
  }
}

class GenreChipBar extends StatelessWidget {
  const GenreChipBar({
    super.key,
    required this.genres,
    required this.selectedGenreId,
    required this.enabled,
    required this.onSelected,
  });

  final List<TmdbGenreDto> genres;

  /// null = "전체"
  final int? selectedGenreId;
  final bool enabled;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    // 첫 Chip은 "전체"(id 없음), 나머지는 Genre API의 id/name 그대로 사용합니다.
    final items = <({int? id, String name})>[
      (id: null, name: '전체'),
      for (final genre in genres) (id: genre.id, name: genre.name),
    ];

    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          return ChoiceChip(
            label: Text(item.name),
            selected: selectedGenreId == item.id,
            // onSelected가 null이면 Chip이 비활성화됩니다.
            onSelected: enabled ? (_) => onSelected(item.id) : null,
          );
        },
      ),
    );
  }
}
