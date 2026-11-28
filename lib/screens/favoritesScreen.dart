import 'package:flutter/material.dart';
import 'package:movielog/data/models/favorite_list_item.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/widgets/movie_card.dart';
import 'package:movielog/widgets/movielog_button.dart';
import 'package:provider/provider.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onOpenMovie});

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('내 즐겨찾기'), centerTitle: true),
      body: Consumer<FavoritesViewModel>(
        builder: (context, vm, _) {
          switch (vm.phase) {
            case LoadPhase.idle:
            case LoadPhase.loading:
              return const Center(child: CircularProgressIndicator());
            case LoadPhase.empty:
              return const Center(child: Text('아직 즐겨찾기한 영화가 없습니다.'));
            case LoadPhase.error:
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(vm.errorMessage ?? '조회 오류입니다.'),
                    const SizedBox(height: 12),
                    MovieLogButton(label: '다시 시도', onPressed: vm.refresh),
                  ],
                ),
              );
            case LoadPhase.ready:
              return RefreshIndicator(
                onRefresh: () => vm.refresh(silent: true),
                child: GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 20,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.62,
                  ),
                  itemCount: vm.items.length,
                  itemBuilder: (context, index) {
                    final item = vm.items[index];
                    final movie = item.movie;

                    // 영화 한 건 정보 실패: 그 카드만 placeholder + 재조회
                    if (movie == null) return _FailedCard(item: item, vm: vm);

                    return MovieCard(
                      movie: movie,
                      onTap: () async {
                        await widget.onOpenMovie(movie);
                        if (!mounted) return;
                        // 상세에서 해제하고 돌아오면 목록을 다시 조회
                        await vm.refresh(silent: true);
                      },
                    );
                  },
                ),
              );
          }
        },
      ),
    );
  }
}

class _FailedCard extends StatelessWidget {
  const _FailedCard({required this.item, required this.vm});

  final FavoriteListItem item;
  final FavoritesViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.broken_image_outlined, size: 40),
          ),
        ),
        const SizedBox(height: 8),
        Text('영화 #${item.favorite.movieId}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(item.errorMessage ?? '정보가 없습니다.',
            style: Theme.of(context).textTheme.bodySmall),
        TextButton(
          onPressed: () => vm.retryMovie(item.favorite.movieId),
          child: const Text('정보 재조회'),
        ),
      ],
    );
  }
}
