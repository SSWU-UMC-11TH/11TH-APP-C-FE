import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../data/models/rating_dto.dart';
import '../data/models/rating_request.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/rating_api_service.dart';
import 'auth_view_model.dart';
import 'session_ratings.dart';
import 'submit_status.dart';

/// 영화 상세 화면 전용 ViewModel: 현재 영화 DTO와 평점 "등록" 상태를 관리합니다.
class MovieDetailViewModel extends ChangeNotifier {
  MovieDetailViewModel(
    this._ratingService,
    this._sessionRatings,
    this._auth,
    this.movie,
  );

  final RatingApiService _ratingService;
  final SessionRatings _sessionRatings;
  final AuthViewModel _auth;
  final TmdbMovieDto movie;

  SubmitStatus submitStatus = SubmitStatus.idle;
  String? submitMessage;

  /// 이번 세션에서 이 영화에 등록한 평점 (등록 result로 화면 갱신)
  RatingDto? createdRating;
  bool _disposed = false;

  bool get canRate => _auth.status == AuthStatus.signedIn;

  Future<void> createRating({required int score, String? comment}) async {
    if (submitStatus == SubmitStatus.submitting) return; // 중복 요청 방지
    final version = _auth.sessionVersion;
    submitStatus = SubmitStatus.submitting;
    submitMessage = null;
    _notify();

    try {
      final rating = await _ratingService.createRating(
        CreateRatingRequest(
          // TMDB movie.id를 그대로 movieId로 보냅니다. body에 memberId는 없습니다.
          movieId: movie.id,
          score: score,
          comment: comment,
        ),
      );
      // 로그아웃·회원 전환 뒤 늦게 도착한 응답은 반영하지 않습니다.
      if (_disposed || version != _auth.sessionVersion) return;
      createdRating = rating;
      _sessionRatings.add(version, rating, movie);
      submitStatus = SubmitStatus.success;
    } on DioException catch (error) {
      if (_disposed || version != _auth.sessionVersion) return;
      submitStatus = SubmitStatus.error;
      final code = apiErrorCode(error);
      if (isSessionExpiredCode(code)) {
        submitMessage = '로그인이 만료됐어요. 다시 로그인해 주세요.';
        await _auth.expireSession(); // Router가 /login으로 이동
        return;
      }
      submitMessage = switch (code) {
        'RATING409_1' => '이미 이 영화에 평점을 남겼어요. 마이페이지의 "내가 등록한 평점"을 확인해 주세요.',
        'MEMBER404_1' => '회원 정보를 찾을 수 없어요. 다시 로그인해 주세요.',
        _ => apiErrorMessage(error) ?? '저장하지 못했습니다. 잠시 후 다시 시도해 주세요.',
      };
    } catch (error) {
      if (_disposed || version != _auth.sessionVersion) return;
      submitStatus = SubmitStatus.error;
      submitMessage = '저장하지 못했습니다. 잠시 후 다시 시도해 주세요.';
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
