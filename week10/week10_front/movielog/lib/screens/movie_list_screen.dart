import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../view_models/load_phase.dart';
import '../view_models/movie_list_view_model.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/genre_chip_bar.dart';
import '../widgets/genre_filter_sheet.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movie_list_empty.dart';
import '../widgets/movie_list_error.dart';
import '../widgets/movie_list_loading.dart';
import '../widgets/movie_page_footer.dart';

/// 영화 목록 화면 (View).
///
/// [5주차] 장르 목록·선택 상태는 [MovieListViewModel]이 가진다.
/// [9주차] 5주차의 "Discover 최대 30개 수집" 대신 [PagedMoviesViewModel]이 첫 page만
/// 불러오고, 카드 목록 아래의 footer로 다음 page를 이어 붙인다.
/// 목록 카드·장르 필터·하단 NavigationBar는 그대로 유지한다.
///
/// [Challenge] [infiniteScroll]이 true면 "더 보기" 버튼 없이, 목록을 아래로 스크롤해
/// 끝에 가까워졌을 때 다음 page를 자동으로 불러온다. false면 "더 보기" 버튼으로 불러온다.
class MovieListScreen extends StatefulWidget {
  const MovieListScreen({super.key, this.infiniteScroll = true});

  final bool infiniteScroll;

  @override
  State<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends State<MovieListScreen> {
  /// [Challenge] 남은 스크롤 거리가 이 값 이하이면 다음 page를 불러온다.
  static const double _loadMoreThreshold = 400;

  /// [Challenge] 목록의 스크롤 위치를 확인하는 Controller.
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreIfNearEnd);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_loadMoreIfNearEnd);
    _scrollController.dispose();
    super.dispose();
  }

  /// [Challenge] 목록의 끝에 가까워지면 다음 page를 요청한다.
  ///
  /// 중복 요청 방지(isLoadingMore·hasMore·phase)는 PagedMoviesViewModel이 그대로 맡는다.
  /// 다음 page 조회에 실패했을 때는 자동으로 다시 부르지 않고, footer의 재시도 버튼을 기다린다.
  void _loadMoreIfNearEnd() {
    if (!widget.infiniteScroll || !mounted) return;
    if (!_scrollController.hasClients) return;
    final viewModel = context.read<PagedMoviesViewModel>();
    if (viewModel.loadMoreError != null) return;
    // extentAfter: 지금 위치에서 목록 끝까지 남은 스크롤 거리
    if (_scrollController.position.extentAfter <= _loadMoreThreshold) {
      viewModel.loadNextPage();
    }
  }

  /// 현재 선택한 장르 그대로 목록·page를 비우고 첫 page부터 다시 불러온다.
  /// (오류 화면의 다시 시도, 당겨서 새로고침)
  Future<void> _reload() {
    final listViewModel = context.read<MovieListViewModel>();
    // 장르 Chip을 불러오지 못했었다면 함께 다시 불러온다.
    unawaited(listViewModel.loadGenres());
    return context.read<PagedMoviesViewModel>().loadInitial(
          genreIds: listViewModel.selectedGenreIds,
        );
  }

  /// 장르가 바뀌면 이전 목록을 비우고 첫 page부터 다시 불러온다.
  ///
  /// 요청 중에도 장르를 바꿀 수 있다. PagedMoviesViewModel이 generation을 올려
  /// 이전 장르의 늦은 응답이 새 목록에 섞이지 않게 한다.
  void _selectGenres(List<int>? genreIds) {
    final listViewModel = context.read<MovieListViewModel>();
    // 같은 조건을 다시 고르면 요청하지 않는다.
    if (!listViewModel.selectGenres(genreIds)) return;
    unawaited(
      context.read<PagedMoviesViewModel>().loadInitial(
            genreIds: listViewModel.selectedGenreIds,
          ),
    );
  }

  /// [5주차 Challenge] 여러 장르를 고르는 BottomSheet.
  Future<void> _openFilterSheet(MovieListViewModel listViewModel) async {
    final result = await GenreFilterSheet.show(
      context,
      genres: listViewModel.genres,
      initialSelection: {...?listViewModel.selectedGenreIds},
    );

    // 확인을 누르지 않고 닫은 경우(null)에는 기존 필터를 유지한다.
    if (result == null || !mounted) return;
    // 확인을 누르면 목록과 page를 초기화하고 첫 page부터 다시 불러온다.
    _selectGenres(result.toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        scrolledUnderElevation: 0,
        title: const Text(
          '영화',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        actions: [
          // [9주차] 검색 화면으로 이동한다. (root Navigator 위에 push)
          IconButton(
            tooltip: '영화 검색',
            onPressed: () => context.push('/movies/search'),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      // ViewModel이 notifyListeners()를 부르면 Consumer의 builder만 다시 실행된다.
      body: Consumer2<MovieListViewModel, PagedMoviesViewModel>(
        builder: (context, listViewModel, viewModel, child) {
          final selectedCount = listViewModel.selectedGenreIds?.length ?? 0;

          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: GenreChipBar(
                      genres: listViewModel.genres,
                      selectedGenreIds: listViewModel.selectedGenreIds,
                      onSelected: (genre) {
                        // '전체'(null)는 with_genres 없이 요청한다.
                        _selectGenres(genre == null ? null : [genre.id]);
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: '장르 필터',
                    onPressed: listViewModel.genres.isEmpty
                        ? null
                        : () => _openFilterSheet(listViewModel),
                    icon: Badge(
                      isLabelVisible: selectedCount > 1,
                      label: Text('$selectedCount'),
                      child: const Icon(
                        Icons.filter_list,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(child: _buildBody(listViewModel, viewModel)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    MovieListViewModel listViewModel,
    PagedMoviesViewModel viewModel,
  ) {
    if (widget.infiniteScroll && viewModel.phase == LoadPhase.ready) {
      // [Challenge] 불러온 카드가 화면을 다 채우지 못하면 스크롤이 일어나지 않는다.
      // 그래서 목록이 그려진 뒤에도 끝에 가까운지 한 번 확인한다.
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadMoreIfNearEnd());
    }

    return switch (viewModel.phase) {
      // 첫 로딩(장르가 바뀐 새 조건의 첫 page 포함)
      LoadPhase.idle || LoadPhase.loading => const MovieListLoading(),
      LoadPhase.error => MovieListError(
          message: viewModel.errorMessage,
          onRetry: _reload,
        ),
      LoadPhase.empty => const MovieListEmpty(),
      // Loading 상태에서는 RefreshIndicator 자체가 없으므로 당겨도 동작하지 않는다.
      LoadPhase.ready => RefreshIndicator(
          color: AppColors.primary,
          // 새로고침: 목록·page를 비우고 같은 장르의 첫 page부터 다시 불러온다.
          onRefresh: _reload,
          child: MovieGrid(
            controller: _scrollController,
            movies: viewModel.movies,
            genreNames: {
              for (final genre in listViewModel.genres) genre.id: genre.name,
            },
            // 다음 page를 불러오는 동안에도 기존 카드는 그대로 둔다.
            footer: MoviePageFooter(
              vm: viewModel,
              showLoadMoreButton: !widget.infiniteScroll,
            ),
          ),
        ),
    };
  }
}
