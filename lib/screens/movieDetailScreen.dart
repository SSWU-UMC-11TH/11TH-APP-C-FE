import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/service/tmdb_movie_service.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';
import 'package:movielog/view_models/movie_detail_view_model.dart';
import 'package:movielog/view_models/submit_status.dart';
import 'package:movielog/widgets/error_view.dart';
import 'package:movielog/widgets/favorite_button.dart';
import 'package:movielog/widgets/loading_view.dart';
import 'package:movielog/widgets/rating_dialog.dart';
import 'package:movielog/widgets/tmdb_poster_image.dart';
import 'package:provider/provider.dart';

class MovieDetailScreen extends StatefulWidget {
  final int movieId;
  final TmdbMovieDto? movie;

  const MovieDetailScreen({super.key, required this.movieId, this.movie});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  TmdbMovieDto? _movie;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _movie = widget.movie;
    if (_movie == null) _loadMovie(); // 직접 접근·새로고침 대비
    // 화면이 처음 만들어질 때 서버의 즐겨찾기 여부를 한 번만 조회 (build에서는 조회하지 않음)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel>().load();
    });
  }

  Future<void> _loadMovie() async {
    final service = context.read<TmdbMovieService>();
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final movie = await service.findMovieById(widget.movieId);
      if (!mounted) return;
      setState(() {
        _movie = movie;
        _loading = false;
        _failed = movie == null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _showRatingDialog() async {
    final vm = context.read<MovieDetailViewModel>();
    final messenger = ScaffoldMessenger.of(context);

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        onSubmit: (score, comment) async {
          await vm.createRating(score: score, comment: comment);
          if (vm.submitStatus != SubmitStatus.success) {
            throw StateError(vm.submitMessage ?? '저장에 실패했습니다.');
          }
        },
      ),
    );

    if (saved != true) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(content: Text('평점을 등록했어요. 마이페이지에서 확인할 수 있어요.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(appBar: AppBar(), body: const LoadingView());
    }

    final movie = _movie;
    if (movie == null || _failed) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          message: '영화 정보를 불러오지 못했어요.\n(영화 ID: ${widget.movieId})',
          onRetry: _loadMovie,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(movie.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: TmdbPosterImage(
                posterPath: movie.posterPath,
                width: double.infinity,
                height: 360,
              ),
            ),
            const SizedBox(height: 16),
            // 제목·정보 오른쪽에 북마크 버튼
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(movie.title,
                          style: Theme.of(context).textTheme.headlineSmall),
                      if (movie.releaseYear != null) Text(movie.releaseYear!),
                    ],
                  ),
                ),
                const FavoriteButton(),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                RatingBarIndicator(
                  rating: movie.voteAverage / 2,
                  itemCount: 5,
                  itemSize: 24,
                  itemBuilder: (context, index) =>
                      const Icon(Icons.star, color: Colors.amber),
                ),
                const SizedBox(width: 8),
                Text(movie.voteAverage.toStringAsFixed(1)),
              ],
            ),
            const SizedBox(height: 16),
            if (movie.overview.isEmpty)
              const Center(child: Text('줄거리 정보가 없어요.'))
            else
              Text(movie.overview),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _showRatingDialog,
                icon: const Icon(Icons.rate_review_outlined),
                label: const Text('평점 남기기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
