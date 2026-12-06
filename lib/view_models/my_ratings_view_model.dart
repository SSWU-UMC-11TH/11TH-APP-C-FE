import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/errors/user_facing_exception.dart';
import '../core/network/api_error.dart';
import '../data/models/rating_with_movie.dart';
import '../data/services/rating_api_service.dart';
import 'auth_view_model.dart';
import 'session_ratings.dart';

/// "내가 등록한 평점" 화면 전용 ViewModel.
/// 이번 로그인 세션에서 등록한 평점을 v7 토큰 기반 PATCH·DELETE로 수정·삭제합니다.
/// memberId는 어디에도 보내지 않습니다. 누구인지는 Authorization Header가 알려줍니다.
class MyRatingsViewModel extends ChangeNotifier {
  MyRatingsViewModel(this._service, this._sessionRatings, this._auth) {
    _sessionRatings.addListener(_notify);
  }

  final RatingApiService _service;
  final SessionRatings _sessionRatings;
  final AuthViewModel _auth;
  bool _disposed = false;

  List<RatingWithMovie> get ratings =>
      _sessionRatings.itemsFor(_auth.sessionVersion);

  bool _isCurrentSession(int version) =>
      !_disposed &&
      version == _auth.sessionVersion &&
      _auth.status == AuthStatus.signedIn;

  /// PATCH /v8/ratings/{ratingId}: score·comment를 함께 보냅니다.
  /// 성공 result(Rating)로 카드만 교체합니다.
  Future<void> updateRating({
    required int ratingId,
    required int score,
    String? comment,
  }) async {
    final version = _auth.sessionVersion;
    try {
      final updated = await _service.updateRating(
        ratingId: ratingId,
        score: score,
        comment: comment,
      );
      // 로그아웃·회원 전환 뒤 늦게 도착한 응답은 반영하지 않습니다.
      if (!_isCurrentSession(version)) return;
      _sessionRatings.replace(version, updated);
    } on DioException catch (error) {
      await _handleWriteError(error, version, ratingId);
    }
  }

  /// DELETE /v8/ratings/{ratingId}: 200 + result null → 목록에서 제거합니다.
  Future<void> deleteRating(int ratingId) async {
    final version = _auth.sessionVersion;
    try {
      await _service.deleteRating(ratingId);
      if (!_isCurrentSession(version)) return;
      _sessionRatings.remove(version, ratingId);
    } on DioException catch (error) {
      await _handleWriteError(error, version, ratingId);
    }
  }

  /// - AUTH401_2/3/4: 세션 정리 → Router가 /login으로 이동 (Dialog도 함께 닫힘)
  /// - RATING403_1: 남의 평점 → 안내만, 로그아웃하지 않음
  /// - RATING404_1: 이미 없는 평점 → 목록에서 제거하고 안내
  /// - COMMON400 등: 서버 message 그대로 안내 (입력 유지)
  Future<Never> _handleWriteError(
    DioException error,
    int version,
    int ratingId,
  ) async {
    final code = apiErrorCode(error);
    debugPrint(
      '[MyRatingsViewModel] 쓰기 실패 status=${error.response?.statusCode} code=$code',
    );
    if (isSessionExpiredCode(code)) {
      if (version == _auth.sessionVersion) await _auth.expireSession();
      throw const UserFacingException('로그인이 만료됐어요. 다시 로그인해 주세요.');
    }
    if (code == 'RATING404_1' && _isCurrentSession(version)) {
      _sessionRatings.remove(version, ratingId);
    }
    throw UserFacingException(
      code == 'RATING403_1'
          ? '본인이 작성한 평점만 수정하거나 삭제할 수 있어요.'
          : apiErrorMessage(error) ?? '요청에 실패했어요. 잠시 후 다시 시도해 주세요.',
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionRatings.removeListener(_notify);
    super.dispose();
  }
}
