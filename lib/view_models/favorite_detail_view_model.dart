import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/safe_notify.dart';
import '../data/services/favorite_api_service.dart';

/// 영화 상세의 즐겨찾기(북마크) 상태.
/// 서버 성공을 확인한 뒤에만 북마크를 바꿉니다. (optimistic update 사용 X)
class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel({
    required this.movieId,
    required this.favoriteApi,
    required this.sessionGuard,
    required this.accountId,
    required this.onSessionExpired,
  });

  /// 상세 화면의 TMDB 영화 ID. 즐겨찾기 경로에는 favoriteId가 아니라 이 값을 씁니다.
  final int movieId;
  final FavoriteApiService favoriteApi;
  final SessionGuard sessionGuard;
  final String accountId;

  /// AUTH401_2/3/4일 때 호출 (8주차 AuthViewModel.expireSession)
  final Future<void> Function() onSessionExpired;

  bool isFavorite = false;
  bool hasLoadedStatus = false;
  bool isLoading = false; // 첫 여부 조회 중
  bool isSaving = false; // 등록·해제 중
  String? errorMessage;

  ({int generation, bool ok}) _snapshot() {
    final generation = sessionGuard.generation;
    return (
      generation: generation,
      ok: sessionGuard.isCurrent(generation, accountId) && !isDisposed,
    );
  }

  bool _isCurrent(int generation) =>
      sessionGuard.isCurrent(generation, accountId) && !isDisposed;

  /// 세션 만료 코드면 현재 세션일 때만 한 번 정리합니다.
  /// (이전 계정에서 늦게 온 401이 현재 계정을 로그아웃시키지 않게)
  Future<bool> _handleExpired(Object error, int generation) async {
    if (error is DioException && isSessionExpiredCode(apiErrorCode(error))) {
      if (_isCurrent(generation)) await onSessionExpired();
      return true;
    }
    return false;
  }

  /// 상세 화면 초기화 때 한 번 호출합니다. (build()에서 호출하지 않음)
  Future<void> load() async {
    if (isLoading || isSaving) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      final result = await favoriteApi.checkFavorite(movieId: movieId);
      if (!_isCurrent(snap.generation)) return;
      isFavorite = result.isFavorite;
      hasLoadedStatus = true;
    } catch (error) {
      if (await _handleExpired(error, snap.generation)) return;
      if (!_isCurrent(snap.generation)) return;
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (_isCurrent(snap.generation)) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  /// 요청 중에는 중복 탭을 막고, 서버 성공 뒤에 북마크를 바꿉니다.
  /// timeout 등으로 실패해도 같은 POST를 자동으로 다시 보내지 않습니다.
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
        await favoriteApi.deleteFavorite(movieId: movieId);
        if (!_isCurrent(snap.generation)) return;
        isFavorite = false;
      } else {
        await favoriteApi.addFavorite(movieId: movieId);
        if (!_isCurrent(snap.generation)) return;
        isFavorite = true;
      }
    } on DioException catch (error) {
      if (await _handleExpired(error, snap.generation)) return;
      if (!_isCurrent(snap.generation)) return;
      final code = apiErrorCode(error);
      // 이미 등록(409)·이미 해제(404)면 추가 요청을 반복하지 않고 서버의 현재 여부로 맞춥니다.
      if (code == 'FAVORITE409_1' || code == 'FAVORITE404_1') {
        try {
          final synced = await favoriteApi.checkFavorite(movieId: movieId);
          if (!_isCurrent(snap.generation)) return;
          isFavorite = synced.isFavorite;
          errorMessage = null;
        } catch (syncError) {
          if (await _handleExpired(syncError, snap.generation)) return;
          if (!_isCurrent(snap.generation)) return;
          isFavorite = before;
          errorMessage = '서버 상태를 다시 확인하지 못했습니다.';
        }
      } else if (code == 'MEMBER404_1') {
        // 회원 없음은 즐겨찾기 없음(FAVORITE404_1)과 다른 상황입니다.
        isFavorite = before;
        errorMessage = '회원 정보를 찾을 수 없습니다. 다시 로그인해 주세요.';
      } else {
        // 네트워크·403 등: 로그아웃하지 않고 이전 아이콘을 유지합니다.
        isFavorite = before;
        errorMessage = before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
      }
    } catch (_) {
      if (!_isCurrent(snap.generation)) return;
      isFavorite = before;
      errorMessage = before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
    } finally {
      if (_isCurrent(snap.generation)) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }
}
