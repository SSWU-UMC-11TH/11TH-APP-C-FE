import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/favorite_list_item.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_theme.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_grid.dart';
import '../widgets/movielog_button.dart';

/// [9주차] 내 즐겨찾기 화면. 마이페이지의 '내 즐겨찾기' 행에서 들어온다. (/my/favorites)
///
/// root Navigator 위에 push되므로 하단 NavigationBar가 보이지 않고,
/// AppBar 왼쪽에 뒤로가기 버튼, 가운데에 제목이 온다.
///
/// 목록 · 빈 목록 · 조회 오류 · 영화 정보 한 건 조회 실패를 서로 다르게 보여 준다.
/// 카드를 눌러 상세에서 즐겨찾기를 해제하고 돌아오면 목록을 다시 조회한다.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.onOpenMovie,
  });

  /// 영화 상세로 이동한다. 상세에서 돌아오면(pop) 끝나는 Future를 돌려준다.
  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();

    // refresh()는 첫 줄에서 상태를 바꾸고 알림을 보낸다.
    // 첫 build 도중에 실행되지 않도록 addPostFrameCallback 안에서 호출한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<FavoritesViewModel>().refresh();
      }
    });
  }

  /// 상세로 이동했다가 돌아오면 목록을 다시 조회한다.
  /// (상세에서 즐겨찾기를 해제했다면 그 영화가 목록에서 사라진다)
  Future<void> _openMovie(FavoritesViewModel vm, TmdbMovieDto movie) async {
    await widget.onOpenMovie(movie);

    if (!mounted) return;

    await vm.refresh(); // ViewModel도 같은 현재 세션인지 다시 확인한다.
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: const Text(
            '내 즐겨찾기',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
        body: Consumer<FavoritesViewModel>(
          builder: (context, vm, _) {
            if (vm.phase == LoadPhase.idle || vm.phase == LoadPhase.loading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (vm.phase == LoadPhase.empty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    '아직 즐겨찾기한 영화가 없습니다.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.textSub),
                  ),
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
                        onPressed: vm.refresh,
                      ),
                    ],
                  ),
                ),
              );
            }

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: vm.refresh,
              child: GridView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: movieGridPadding,
                gridDelegate: movieGridDelegate,
                itemCount: vm.items.length,
                itemBuilder: (context, index) {
                  final item = vm.items[index], movie = item.movie;

                  // 영화 정보를 가져오지 못한 카드만 placeholder와 재조회 버튼을 보여 준다.
                  // 다른 카드는 그대로 둔다.
                  if (movie == null) {
                    return _FavoritePlaceholderCard(
                      item: item,
                      isRetrying: vm.isRetrying(item.favorite.movieId),
                      onRetry: () => vm.retryMovie(item.favorite.movieId),
                    );
                  }

                  // 영화 목록과 같은 기존 영화 카드를 재사용한다.
                  return MovieCard(
                    movie: movie,
                    onTap: () => _openMovie(vm, movie),
                  );
                },
              ),
            );
          },
        ),
      );
}

/// TMDB 영화 정보를 가져오지 못한 즐겨찾기 카드.
///
/// 즐겨찾기 자체(favoriteId·movieId)는 조회됐으므로 목록에서 빼지 않고,
/// placeholder와 "정보 재조회" 버튼을 보여 준다. 이 카드만 다시 조회한다.
class _FavoritePlaceholderCard extends StatelessWidget {
  const _FavoritePlaceholderCard({
    required this.item,
    required this.isRetrying,
    required this.onRetry,
  });

  final FavoriteListItem item;
  final bool isRetrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.posterPlaceholder,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.broken_image_outlined,
              size: 32,
              color: AppColors.textSub,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '영화 #${item.favorite.movieId}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          item.errorMessage ?? '정보가 없습니다.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.textSub),
        ),
        const SizedBox(height: 8),
        MovieLogButton(
          label: '정보 재조회',
          width: double.infinity,
          isLoading: isRetrying,
          onPressed: onRetry,
        ),
      ],
    );
  }
}
