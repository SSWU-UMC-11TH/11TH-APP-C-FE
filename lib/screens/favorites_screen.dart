import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/favorite_list_item.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_list_states.dart';
import '../widgets/movielog_button.dart';

/// 내 즐겨찾기(/my/favorites).
/// 목록 / 빈 목록 / 조회 오류 / 영화 정보 한 건 실패(placeholder 카드)를 서로 다른 화면으로 보여 줍니다.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onOpenMovie});

  /// 상세 화면을 push하고, 돌아올 때까지 기다립니다.
  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoritesViewModel>().refresh();
    });
  }

  /// 상세에서 즐겨찾기를 해제하고 뒤로가기하면 목록을 다시 조회해 사라지게 합니다.
  Future<void> _open(TmdbMovieDto movie) async {
    final vm = context.read<FavoritesViewModel>();
    await widget.onOpenMovie(movie);
    if (!mounted) return;
    await vm.refresh(); // ViewModel도 같은 현재 세션인지 다시 확인합니다.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '내 즐겨찾기',
        centerTitle: true,
        onBack: () => context.pop(),
      ),
      body: Consumer<FavoritesViewModel>(
        builder: (context, vm, _) {
          return switch (vm.phase) {
            LoadPhase.idle || LoadPhase.loading => const MovieListLoading(),
            LoadPhase.error => MovieListError(
                message: vm.errorMessage,
                onRetry: vm.refresh,
              ),
            LoadPhase.empty => const MovieListEmpty(
                message: '아직 즐겨찾기한 영화가 없습니다.',
              ),
            LoadPhase.ready => RefreshIndicator(
                onRefresh: vm.refresh,
                child: GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: vm.items.length,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.55,
                  ),
                  itemBuilder: (context, index) {
                    final item = vm.items[index];
                    final movie = item.movie;
                    // 기존 영화 카드를 재사용하고, 탭은 돌아온 뒤 갱신하도록 바꿉니다.
                    if (movie != null) {
                      return MovieCard(movie: movie, onTap: () => _open(movie));
                    }
                    return _MissingMovieCard(
                      item: item,
                      onRetry: () => vm.retryMovie(item.favorite.movieId),
                    );
                  },
                ),
              ),
          };
        },
      ),
    );
  }
}

/// TMDB 정보를 못 가져온 즐겨찾기 한 건: 다른 카드는 그대로 두고 이 카드만 재조회합니다.
class _MissingMovieCard extends StatelessWidget {
  const _MissingMovieCard({required this.item, required this.onRetry});

  final FavoriteListItem item;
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
              color: AppColors.card,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.broken_image_outlined,
                  size: 40,
                  color: AppColors.gray,
                ),
                const SizedBox(height: 8),
                Text(
                  item.errorMessage ?? '영화 정보가 없습니다.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmall,
                ),
                const SizedBox(height: 12),
                MovieLogButton(
                  label: '정보 재조회',
                  width: 110,
                  isLoading: item.isRetrying,
                  onPressed: item.isRetrying ? null : onRetry,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '영화 #${item.favorite.movieId}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.titleMedium,
        ),
      ],
    );
  }
}
