import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:movielog/core/network/api_error.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/core/utils/safe_notify.dart';
import 'package:movielog/data/service/favorite_api_service.dart';

class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel({
    required this.movieId,
    required this.favoriteApi,
    required this.sessionGuard,
    required this.accountId,
    required this.onSessionExpired,
  });

  final int movieId; // TmdbMovieDto.id (favoriteId가 아님)
  final FavoriteApiService favoriteApi;
  final SessionGuard sessionGuard;
  final String accountId;
  final Future<void> Function() onSessionExpired; // AuthViewModel.expireSession

  bool isFavorite = false;
  bool hasLoadedStatus = false;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  bool _alive(int generation) =>
      !isDisposed && sessionGuard.isCurrent(generation, accountId);

  Future<void> load() async {
    if (isLoading || isSaving) return;
    final gen = sessionGuard.generation;
    if (!_alive(gen)) return;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      final result = await favoriteApi.checkFavorite(movieId: movieId);
      if (!_alive(gen)) return;
      isFavorite = result.isFavorite;
      hasLoadedStatus = true;
    } on DioException catch (error) {
      if (!_alive(gen)) return;
      if (isSessionExpiredCode(apiErrorCode(error))) {
        await onSessionExpired(); // 401 만료만 세션 정리
        return;
      }
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } catch (_) {
      if (!_alive(gen)) return;
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (_alive(gen)) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  /// 서버 성공을 확인한 뒤에 상태를 바꿉니다(낙관적 업데이트 없음).
  /// Snackbar에 보여줄 문구를 반환하고, 보여줄 게 없으면 null을 반환합니다.
  Future<String?> toggle() async {
    if (isSaving || isLoading || !hasLoadedStatus) return null;
    final gen = sessionGuard.generation;
    if (!_alive(gen)) return null;
    final before = isFavorite;
    String? message;
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      if (before) {
        await favoriteApi.deleteFavorite(movieId: movieId);
        if (!_alive(gen)) return null;
        isFavorite = false;
        message = '즐겨찾기에서 삭제했습니다.';
      } else {
        await favoriteApi.addFavorite(movieId: movieId);
        if (!_alive(gen)) return null;
        isFavorite = true;
        message = '즐겨찾기에 추가했습니다.';
      }
    } on DioException catch (error) {
      if (!_alive(gen)) return null;
      final code = apiErrorCode(error);
      if (isSessionExpiredCode(code)) {
        await onSessionExpired();
        return null;
      }
      // 이미 등록(409) / 이미 해제(404): POST·DELETE를 반복하지 않고 현재 여부를 GET으로 맞춥니다.
      if (code == 'FAVORITE409_1' || code == 'FAVORITE404_1') {
        try {
          final synced = await favoriteApi.checkFavorite(movieId: movieId);
          if (!_alive(gen)) return null;
          isFavorite = synced.isFavorite;
          message = '서버 상태에 맞춰 즐겨찾기를 갱신했습니다.';
        } catch (error) {
          if (!_alive(gen)) return null;
          if (error is DioException &&
              isSessionExpiredCode(apiErrorCode(error))) {
            await onSessionExpired();
            return null;
          }
          isFavorite = before;
          message = errorMessage = '서버 상태를 다시 확인하지 못했습니다.';
        }
      } else {
        isFavorite = before;
        message = errorMessage =
            before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
      }
    } catch (_) {
      if (!_alive(gen)) return null;
      isFavorite = before;
      message = errorMessage =
          before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
    } finally {
      if (_alive(gen)) {
        isSaving = false;
        notifyIfAlive();
      }
    }
    return message;
  }
}
