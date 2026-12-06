import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/map_bounded.dart';
import '../core/utils/safe_notify.dart';
import '../data/models/favorite_list_item.dart';
import '../data/models/favorite_response_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

/// 내 즐겨찾기 화면 상태.
/// MovieLog 즐겨찾기(movieId) + TMDB 영화 정보(제목·포스터)를 movieId로 합쳐 카드로 만듭니다.
/// 사용자별 즐겨찾기는 이 ViewModel에만 있고, 계정이 바뀌면 Route의 ValueKey로 새로 만들어집니다.
class FavoritesViewModel extends ChangeNotifier with SafeNotify {
  FavoritesViewModel({
    required this.favoriteApi,
    required this.tmdbApi,
    required this.sessionGuard,
    required this.accountId,
    required this.onSessionExpired,
    this.enrichmentConcurrency = 5,
  });

  final FavoriteApiService favoriteApi;
  final TmdbMovieService tmdbApi;
  final SessionGuard sessionGuard;
  final String accountId;
  final Future<void> Function() onSessionExpired;
  final int enrichmentConcurrency;

  LoadPhase phase = LoadPhase.idle;
  List<FavoriteListItem> items = const [];
  String? errorMessage;
  int _refreshGeneration = 0;

  bool _isCurrent(int sessionGeneration, int refreshGeneration) =>
      sessionGuard.isCurrent(sessionGeneration, accountId) &&
      refreshGeneration == _refreshGeneration &&
      !isDisposed;

  /// 세션 확인 → 목록 조회 → TMDB 보충(최대 5개씩) → 상태 결정
  Future<void> refresh() async {
    final sessionGeneration = sessionGuard.generation;
    if (!sessionGuard.isCurrent(sessionGeneration, accountId) || isDisposed) {
      return;
    }
    final refreshGeneration = ++_refreshGeneration;
    // 이미 목록이 있으면(상세에서 돌아온 경우) 카드를 지우지 않고 뒤에서 다시 조회합니다.
    if (items.isEmpty) phase = LoadPhase.loading;
    errorMessage = null;
    notifyIfAlive();
    try {
      final favorites = await favoriteApi.fetchMyFavorites();
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      final enriched = await mapBounded(
        favorites,
        enrichmentConcurrency,
        _enrich,
      );
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      items = enriched;
      phase = items.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } catch (error) {
      if (error is DioException && isSessionExpiredCode(apiErrorCode(error))) {
        if (sessionGuard.isCurrent(sessionGeneration, accountId)) {
          await onSessionExpired(); // Router가 /login으로 이동
        }
        return;
      }
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      // 목록 전체 조회 실패: 영화 한 건 실패와 다른 화면입니다.
      items = const [];
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
    } finally {
      if (_isCurrent(sessionGeneration, refreshGeneration)) notifyIfAlive();
    }
  }

  /// 영화 한 건의 TMDB 조회 실패는 그 카드만 placeholder로 바꿉니다. (목록 전체 실패 X)
  Future<FavoriteListItem> _enrich(FavoriteResponseDto favorite) async {
    try {
      final movie = await tmdbApi.fetchMovieDetail(favorite.movieId);
      return FavoriteListItem(favorite: favorite, movie: movie);
    } catch (_) {
      return FavoriteListItem(
        favorite: favorite,
        errorMessage: '영화 정보를 불러오지 못했습니다.',
      );
    }
  }

  /// placeholder 카드의 "정보 재조회": 그 카드만 TMDB에서 다시 가져옵니다.
  Future<void> retryMovie(int movieId) async {
    final sessionGeneration = sessionGuard.generation;
    final refreshGeneration = _refreshGeneration;
    final index = items.indexWhere((e) => e.favorite.movieId == movieId);
    if (index < 0 || items[index].isRetrying || items[index].hasMovie) return;

    _replace(
      movieId,
      FavoriteListItem(favorite: items[index].favorite, isRetrying: true),
    );
    notifyIfAlive();
    final item = await _enrich(items[index].favorite);
    if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
    _replace(movieId, item);
    notifyIfAlive();
  }

  void _replace(int movieId, FavoriteListItem item) {
    items = [
      for (final entry in items)
        entry.favorite.movieId == movieId ? item : entry,
    ];
  }
}
