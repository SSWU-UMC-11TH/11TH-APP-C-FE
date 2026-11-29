import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_theme.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movie_page_footer.dart';
import '../widgets/movielog_button.dart';
import '../widgets/movielog_input.dart';

/// [9주차] 영화 검색 화면. 영화 목록 AppBar의 검색 아이콘에서 들어온다. (/movies/search)
///
/// root Navigator 위에 push되므로 하단 NavigationBar가 보이지 않고,
/// AppBar 왼쪽에 뒤로가기 버튼, 가운데에 제목이 온다.
///
/// - 영화 목록과는 별도의 PagedMoviesViewModel 인스턴스를 쓴다.
/// - 빈 검색어는 서버에 보내지 않고 입력 안내를 보여 준다.
/// - 처음 진입한 상태(idle)와 결과가 없는 상태(empty)를 구분한다.
/// - 새 검색은 page 1부터 시작하고, 결과는 더 보기로 이어서 불러온다.
///
/// [Challenge] 검색어를 제출하지 않아도, 입력을 멈추고 500ms가 지나면 자동으로 검색한다
/// (debounce). 제출 동작(키보드의 검색·돋보기 아이콘)도 그대로 유지한다.
class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({
    super.key,
    required this.onOpenMovie,
  });

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final text = TextEditingController();

  String submittedQuery = '';
  String? inputError;

  /// [Challenge] 입력이 멈추기를 기다리는 타이머.
  Timer? _debounce;

  /// 사용자가 검색어를 제출했을 때(키보드의 검색·돋보기 아이콘) 호출된다.
  void submitSearch(String value) {
    // 대기 중이던 자동 검색이 같은 요청을 한 번 더 보내지 않게 취소한다.
    _debounce?.cancel();
    final query = value.trim();

    if (query.isEmpty) {
      setState(() => inputError = '검색어를 입력합니다.');
      return;
    }

    setState(() {
      inputError = null;
      submittedQuery = query;
    });

    // 새 검색은 이전 결과를 비우고 page 1부터 시작한다.
    // 이전 검색어의 늦은 응답은 ViewModel의 generation이 무시한다.
    context.read<PagedMoviesViewModel>().loadInitial(query: query);
  }

  /// [Challenge] 입력할 때마다 이전 타이머를 취소하고 500ms 타이머를 새로 시작한다.
  /// 입력이 멈춘 뒤의 마지막 검색어만 한 번 요청한다.
  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      // 그 사이 화면이 사라졌다면 아무것도 하지 않는다.
      if (!mounted) return;
      final query = value.trim();
      // 비어 있으면 서버에 보내지 않는다.
      if (query.isEmpty) return;
      // 방금 검색한 검색어와 같으면 다시 요청하지 않는다.
      if (query == submittedQuery) return;
      submitSearch(query);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel(); // 대기 중인 타이머를 취소한다.
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: const Text(
            '영화 검색',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: text,
                      // 키보드의 제출 동작을 검색으로 표시한다.
                      textInputAction: TextInputAction.search,
                      onSubmitted: submitSearch,
                      onChanged: _onChanged,
                      style: const TextStyle(fontSize: 14),
                      decoration: movieLogInputDecoration(
                        hintText: '검색어',
                        errorText: inputError,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '검색',
                    onPressed: () => submitSearch(text.text),
                    icon: const Icon(Icons.search, color: AppColors.primary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Consumer<PagedMoviesViewModel>(
                builder: (context, vm, _) {
                  // 처음 진입한 상태: 아직 요청하지 않았다.
                  if (vm.phase == LoadPhase.idle) {
                    return const _SearchMessage('검색어를 입력합니다.');
                  }

                  if (vm.phase == LoadPhase.loading) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    );
                  }

                  if (vm.phase == LoadPhase.error) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              vm.errorMessage ?? '조회 오류입니다.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textSub,
                              ),
                            ),
                            const SizedBox(height: 16),
                            MovieLogButton(
                              label: '다시 시도',
                              width: 120,
                              onPressed: () => vm.loadInitial(
                                query: submittedQuery,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // 요청은 성공했지만 결과가 없는 상태.
                  if (vm.phase == LoadPhase.empty) {
                    return const _SearchMessage('검색 결과가 없습니다.');
                  }

                  // 검색 결과: 기존 영화 카드 + 더 보기 footer.
                  return MovieGrid(
                    movies: vm.movies,
                    footer: MoviePageFooter(vm: vm),
                    onMovieTap: (movie) => widget.onOpenMovie(movie),
                  );
                },
              ),
            ),
          ],
        ),
      );
}

/// 검색 화면 가운데에 보여 주는 안내 문구. (입력 안내 · 결과 없음)
class _SearchMessage extends StatelessWidget {
  const _SearchMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: AppColors.textSub),
        ),
      ),
    );
  }
}
