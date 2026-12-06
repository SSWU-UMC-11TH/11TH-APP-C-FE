import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_theme.dart';
import '../utils/movie_format.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/movie_detail_view_model.dart';
import '../view_models/submit_status.dart';
import '../widgets/favorite_button.dart';
import '../widgets/rating_dialog.dart';
import '../widgets/tmdb_poster_image.dart';

/// 영화 상세 화면.
///
/// [5주차] Path의 movieId는 TMDB 영화 id다. (배열 index가 아니다)
/// [7주차] 영화 DTO는 MovieDetailLoader가 준비해 MovieDetailViewModel에 넣어 준다.
/// 이 화면에서는 평점 "등록"만 하고, 결과는 같은 화면의 Snackbar로 안내한다.
/// 수정·삭제는 마이페이지의 '내가 등록한 평점' 화면에서 한다.
/// [8주차] 로그인한 사용자만 들어오는 화면이므로 평점 남기기는 항상 켜져 있다.
/// [9주차] 3주차의 화면 내부 mock 즐겨찾기 상태와 "즐겨찾기" 버튼을 없애고,
/// 제목 오른쪽의 FavoriteButton(북마크)이 서버의 즐겨찾기 여부를 보여 준다.
class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  /// Dialog를 닫고 Snackbar로 안내하는 실패 code.
  /// (그 밖의 COMMON400·네트워크 실패는 Dialog를 열어 둔 채 Dialog 안에 이유를 보여 준다)
  static const _dialogClosingCodes = {
    'RATING409_1', // 이미 평점을 남김
    'FAVORITE409_1', // 이미 즐겨찾기함
    'MEMBER404_1', // 회원 없음
  };

  @override
  void initState() {
    super.initState();
    // [9주차] 화면이 처음 만들어질 때 서버의 즐겨찾기 여부를 한 번 조회한다.
    // build()에서는 조회하지 않는다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel>().load();
    });
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      // URL로 바로 들어와 돌아갈 화면이 없으면 영화 목록으로 보낸다.
      context.go('/movies');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// [8주차] 평점 Dialog → 저장(토큰 기반) → 결과 Snackbar.
  ///
  /// [9주차 Challenge] 아직 즐겨찾기하지 않은 영화면 "즐겨찾기에도 추가" 체크박스를 보여 주고
  /// `POST /v8/movie-records`로 평점과 즐겨찾기를 한 번에 저장한다.
  /// 이미 즐겨찾기한 영화는 기존 평점 등록 API(`POST /v8/ratings`)로 평점만 저장한다.
  ///
  /// movieId는 이 화면이 구독 중인 MovieDetailViewModel이 이미 갖고 있으므로
  /// onSubmit 콜백 밖으로 따로 전달하지 않는다.
  Future<void> _openRatingDialog() async {
    final viewModel = context.read<MovieDetailViewModel>();
    final favoriteViewModel = context.read<FavoriteDetailViewModel>();

    // 서버에서 "즐겨찾기 아님"을 확인한 영화일 때만 체크박스를 보여 준다.
    final canAddToFavorites =
        favoriteViewModel.hasLoadedStatus && !favoriteViewModel.isFavorite;

    // Dialog를 닫은 뒤 Snackbar로 안내할 실패가 있었는지.
    var failedAfterClose = false;
    String? closeMessage;

    final closed = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // 저장 중 바깥 탭으로 닫히는 것도 막는다.
      builder: (_) => RatingDialog(
        showAddToFavorite: canAddToFavorites,
        onSubmit: (score, comment, addToFavorites) async {
          if (canAddToFavorites) {
            // 체크하지 않았으면 addToFavorites=false로 보내고, 응답의 favorite은 null이다.
            await viewModel.saveRecord(
              score: score,
              comment: comment,
              addToFavorites: addToFavorites,
            );
          } else {
            await viewModel.createRating(score: score, comment: comment);
          }
          if (viewModel.submitStatus == SubmitStatus.success) return;

          final message = viewModel.submitMessage;
          // - 문구가 없는 실패(세션 만료 401): Dialog를 닫는다. 로그인 화면이 만료를 안내한다.
          // - RATING409_1 · FAVORITE409_1 · MEMBER404_1: Dialog를 닫고 Snackbar로 안내한다.
          if (message == null ||
              _dialogClosingCodes.contains(viewModel.submitErrorCode)) {
            failedAfterClose = true;
            closeMessage = message;
            return;
          }
          // - COMMON400(입력값 오류) · 네트워크 실패: Dialog를 열어 둔 채 Dialog 안에
          //   이유를 보여 준다. 입력한 별점과 코멘트는 그대로 남는다.
          throw RatingDialogException(message);
        },
      ),
    );

    // 저장 요청과 Snackbar 표시는 서로 다른 비동기 경계이므로 mounted를 다시 확인한다.
    if (!mounted || closed != true) return;

    if (failedAfterClose) {
      final message = closeMessage;
      if (message != null) _showMessage(message);
    } else {
      _showMessage('평점을 저장했습니다.');
    }
    // 북마크 상태를 서버 값으로 다시 맞춘다. (함께 등록됐거나, 이미 등록돼 있던 경우)
    if (canAddToFavorites) unawaited(favoriteViewModel.load());
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MovieDetailViewModel>();
    final movie = viewModel.movie;

    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: '뒤로',
          onPressed: _goBack,
          icon: const Icon(Icons.arrow_back, color: AppColors.primary),
        ),
        title: const Text(
          'Cinema Archive',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 0.6,
            child: TmdbPosterImage(
              posterPath: movie.posterPath,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          _MovieInfo(movie: movie),
          const Divider(height: 1, color: AppColors.divider),
          _Synopsis(text: movie.overview),
        ],
      ),
      bottomNavigationBar: _DetailActionBar(onRateTap: _openRatingDialog),
    );
  }
}

/// 제목, 출시 연도, 평균 평점 + 오른쪽의 즐겨찾기(북마크) 버튼.
class _MovieInfo extends StatelessWidget {
  const _MovieInfo({required this.movie});

  final TmdbMovieDto movie;

  @override
  Widget build(BuildContext context) {
    final year = releaseYear(movie.releaseDate);
    final rating = toFivePointRating(movie.voteAverage);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 20),
      // [9주차] 제목·정보 텍스트를 Row로 감싸고 오른쪽에 FavoriteButton을 둔다.
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  movie.title,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                // release_date가 null이면 출시 연도를 표시하지 않는다.
                if (year != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    year,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSub,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    // 읽기 전용 표시. TMDB 평점(0~10)을 5점 만점으로 바꿔 그린다.
                    RatingBarIndicator(
                      rating: rating,
                      itemCount: 5,
                      itemSize: 18,
                      unratedColor: AppColors.starOff,
                      itemBuilder: (context, index) {
                        return const Icon(Icons.star, color: AppColors.primary);
                      },
                    ),
                    const SizedBox(width: 8),
                    Text(
                      rating.toStringAsFixed(1),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const FavoriteButton(),
        ],
      ),
    );
  }
}

class _Synopsis extends StatelessWidget {
  const _Synopsis({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '시놉시스',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          // overview가 비어 있으면 가운데에 안내 문구를 보여준다.
          if (text.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  '줄거리 정보가 없어요.',
                  style: TextStyle(fontSize: 14, color: AppColors.textSub),
                ),
              ),
            )
          else
            Text(text, style: const TextStyle(fontSize: 14, height: 1.7)),
        ],
      ),
    );
  }
}

/// 화면 아래에 고정된 평점 남기기 버튼.
///
/// [9주차] 왼쪽에 있던 mock 즐겨찾기 버튼이 빠졌으므로 전체 너비를 사용한다.
class _DetailActionBar extends StatelessWidget {
  const _DetailActionBar({required this.onRateTap});

  final VoidCallback onRateTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              onPressed: onRateTap,
              icon: const Icon(Icons.rate_review_outlined, size: 18),
              label: const Text('평점 남기기'),
            ),
          ),
        ),
      ),
    );
  }
}
