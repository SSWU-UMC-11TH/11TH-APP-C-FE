import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/empty_view.dart';
import 'package:movielog/widgets/error_view.dart';
import 'package:movielog/widgets/loading_view.dart';
import 'package:movielog/widgets/movie_grid.dart';
import 'package:movielog/widgets/movie_page_footer.dart';
import 'package:provider/provider.dart';

class MovieListScreen extends StatelessWidget {
  const MovieListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text('영화',
            style: TextStyle(
                color: primary, fontWeight: FontWeight.w700, fontSize: 22)),
        actions: [
          IconButton(
            tooltip: '검색',
            onPressed: () => context.push('/movies/search'),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      body: Consumer<PagedMoviesViewModel>(
        builder: (context, vm, child) {
          final genreNames = {for (final g in vm.genres) g.id: g.name};

          return Column(
            children: [
              SizedBox(
                height: 56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: vm.genres.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final int? genreId =
                        index == 0 ? null : vm.genres[index - 1].id;
                    final label = index == 0 ? '전체' : vm.genres[index - 1].name;
                    final selected = vm.selectedGenreId == genreId;

                    return ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      showCheckmark: false,
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                      selectedColor: primary,
                      backgroundColor: const Color(0xFFE9E3F0),
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w600,
                      ),
                      // 장르 변경: 이전 목록을 비우고 첫 page부터. 느린 이전 응답은 generation이 무시
                      onSelected: (_) {
                        if (selected) return;
                        context
                            .read<PagedMoviesViewModel>()
                            .loadInitial(genreId: genreId);
                      },
                    );
                  },
                ),
              ),
              Expanded(
                child: switch (vm.phase) {
                  LoadPhase.idle || LoadPhase.loading => const LoadingView(),
                  LoadPhase.error => ErrorView(
                      onRetry: () => context
                          .read<PagedMoviesViewModel>()
                          .loadInitial(genreId: vm.selectedGenreId),
                    ),
                  LoadPhase.empty =>
                    const EmptyView(message: '이 장르의 영화가 아직 없어요'),
                  LoadPhase.ready => MovieGrid(
                      movies: vm.movies,
                      genreNames: genreNames,
                      footer: MoviePageFooter(vm: vm),
                    ),
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
