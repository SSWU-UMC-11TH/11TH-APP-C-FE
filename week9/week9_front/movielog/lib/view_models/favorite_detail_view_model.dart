import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/safe_notify.dart';
import '../data/services/favorite_api_service.dart';

/// [9주차] 영화 상세 화면의 즐겨찾기(북마크) 상태를 담당하는 ViewModel.
///
/// - isLoading: 첫 여부 조회 중
/// - isSaving: 등록·해제 중 (버튼 비활성화)
/// - isFavorite: 서버에서 확인한 값
/// - errorMessage: Snackbar로 보여줄 실패 문구
///
/// 서버 성공을 확인한 뒤에 북마크를 바꾼다. 결과를 기다리지 않고 먼저 바꾸는 방식
/// (optimistic update)은 쓰지 않는다.
class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel({
    required this.movieId,
    required this.favoriteApi,
    required this.sessionGuard,
    required this.accountId,
    this.onSessionExpired,
  });

  /// 상세 화면의 TMDB 영화 ID. 즐겨찾기 경로에는 favoriteId가 아니라 이 값을 쓴다.
  final int movieId;
  final FavoriteApiService favoriteApi;
  final SessionGuard sessionGuard;
  final String accountId;

  /// 현재 세션의 요청이 `AUTH401_2/3/4`를 받았을 때 8주차의 세션 정리를 요청한다.
  /// (AuthViewModel.expireSession) 이전 세션의 늦은 401은 여기까지 오지 않는다.
  final Future<void> Function()? onSessionExpired;

  bool isFavorite = false;
  bool hasLoadedStatus = false;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  /// 요청을 보내는 시점의 세션 번호와, 지금 요청해도 되는지를 한 번에 돌려준다.
  ({int generation, bool ok}) _snapshot() {
    final generation = sessionGuard.generation;
    return (
      generation: generation,
      ok: sessionGuard.isCurrent(generation, accountId) && !isDisposed,
    );
  }

  /// 응답이 도착했을 때, 요청을 보낸 세션이 아직 현재 세션인지 확인한다.
  bool _isStale(int generation) =>
      !sessionGuard.isCurrent(generation, accountId) || isDisposed;

  /// 서버의 즐겨찾기 여부를 조회한다. 상세 화면 초기화 때 한 번 호출한다.
  Future<void> load() async {
    if (isLoading || isSaving) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      final result = await favoriteApi.checkFavorite(movieId: movieId);
      if (_isStale(snap.generation)) return;
      isFavorite = result.isFavorite;
      hasLoadedStatus = true;
    } on DioException catch (error) {
      if (_isStale(snap.generation)) return;
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
      if (isSessionExpiredCode(apiErrorCode(error))) {
        // 현재 세션의 토큰이 만료·무효(AUTH401_2/3/4)일 때만 세션을 한 번 정리한다.
        // signedOut이 되면 Router가 /login으로 보낸다.
        await onSessionExpired?.call();
      }
    } catch (_) {
      if (_isStale(snap.generation)) return;
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (!_isStale(snap.generation)) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  /// 서버 성공을 확인한 뒤에 북마크 상태를 바꾼다. 요청 중에는 중복 탭을 막는다.
  Future<void> toggle() async {
    if (isSaving || isLoading || !hasLoadedStatus) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    final before = isFavorite;
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      if (before) {
        // 해제: 200에 result가 null이다. 예외가 없으면 성공이다.
        await favoriteApi.deleteFavorite(movieId: movieId);
        if (_isStale(snap.generation)) return;
        isFavorite = false;
      } else {
        await favoriteApi.addFavorite(movieId: movieId);
        if (_isStale(snap.generation)) return;
        isFavorite = true;
      }
    } on DioException catch (error) {
      if (_isStale(snap.generation)) return;
      final code = apiErrorCode(error);
      if (isSessionExpiredCode(code)) {
        // 세션 만료: 북마크는 그대로 두고 세션을 정리한다. (403·네트워크 실패는 여기 오지 않는다)
        isFavorite = before;
        errorMessage = '로그인이 만료됐습니다. 다시 로그인해 주세요.';
        await onSessionExpired?.call();
        return;
      }
      // 이미 등록(409)이거나 이미 해제(404)이면 같은 요청을 반복하지 않고
      // 서버의 현재 여부(GET)로 화면을 맞춘다.
      if (code == 'FAVORITE409_1' || code == 'FAVORITE404_1') {
        try {
          final synced = await favoriteApi.checkFavorite(movieId: movieId);
          if (_isStale(snap.generation)) return;
          isFavorite = synced.isFavorite;
          errorMessage = null;
        } catch (_) {
          if (_isStale(snap.generation)) return;
          isFavorite = before;
          errorMessage = '서버 상태를 다시 확인하지 못했습니다.';
        }
      } else if (code == 'MEMBER404_1') {
        // 회원 없음 404는 즐겨찾기 없음 404(FAVORITE404_1)와 구분한다.
        isFavorite = before;
        errorMessage = '회원 정보를 찾을 수 없습니다.';
      } else {
        // 네트워크 실패·timeout: 이전 버튼 상태를 유지한다. 같은 POST를 자동으로 다시 보내지 않는다.
        isFavorite = before;
        errorMessage = before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
      }
    } catch (_) {
      if (_isStale(snap.generation)) return;
      isFavorite = before;
      errorMessage = before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
    } finally {
      if (!_isStale(snap.generation)) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }
}
