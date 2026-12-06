import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movie_list_states.dart';
import '../widgets/movie_page_footer.dart';

/// 영화 검색(/movies/search). 영화 목록과 별도의 PagedMoviesViewModel 인스턴스를 사용합니다.
/// 검색어를 "제출"할 때만 요청하고, 빈 검색어는 서버에 보내지 않습니다.
class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final _text = TextEditingController();
  String? _inputError;

  void _submitSearch(String value) {
    final query = value.trim();
    if (query.isEmpty) {
      setState(() => _inputError = '검색어를 입력해 주세요.');
      return;
    }
    setState(() => _inputError = null);
    FocusScope.of(context).unfocus();
    // 새 검색은 이전 결과를 비우고 page 1부터 시작합니다. (늦은 이전 응답은 generation이 버림)
    context.read<PagedMoviesViewModel>().loadInitial(query: query);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '영화 검색',
        centerTitle: true,
        onBack: () => context.pop(),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              controller: _text,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: _submitSearch,
              decoration: InputDecoration(
                hintText: '영화 제목을 입력하세요',
                errorText: _inputError,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: '검색',
                  onPressed: () => _submitSearch(_text.text),
                  icon: const Icon(Icons.arrow_forward),
                  color: AppColors.primary,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Expanded(
            child: Consumer<PagedMoviesViewModel>(
              builder: (context, vm, _) {
                return switch (vm.phase) {
                  // 처음 진입(idle)과 결과 없음(empty)을 구분합니다.
                  LoadPhase.idle => Center(
                      child: Text(
                        '검색어를 입력하고 검색해 보세요.',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.gray,
                        ),
                      ),
                    ),
                  LoadPhase.loading => const MovieListLoading(),
                  LoadPhase.error => MovieListError(
                      message: vm.errorMessage,
                      onRetry: vm.retryInitial,
                    ),
                  LoadPhase.empty => MovieListEmpty(
                      message: '"${vm.condition.query}" 검색 결과가 없습니다.',
                    ),
                  LoadPhase.ready => MovieGrid(
                      movies: vm.movies,
                      footer: MoviePageFooter(vm: vm),
                      onOpenMovie: widget.onOpenMovie,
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
