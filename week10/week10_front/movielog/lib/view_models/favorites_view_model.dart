import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/map_bounded.dart';
import '../core/utils/safe_notify.dart';
import '../data/models/favorite_list_item.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

/// [9주차] 내 즐겨찾기 화면 전용 ViewModel.
///
/// 세션 확인 → 즐겨찾기 목록 조회(MovieLog) → 영화 정보 보충(TMDB) → 상태 결정.
/// 즐겨찾기 응답에는 제목·포스터가 없으므로 movieId로 TMDB 영화 정보를 가져와 합친다.
/// 목록 조회 전체가 실패한 경우(phase = error)와 영화 한 건의 정보만 가져오지 못한
/// 경우(item.movie == null)는 다르게 다룬다.
class FavoritesViewModel extends ChangeNotifier with SafeNotify {
  FavoritesViewModel({
    required this.favoriteApi,
    required this.tmdbApi,
    required this.sessionGuard,
    required this.accountId,
    this.onSessionExpired,
    this.enrichmentConcurrency = 5,
  });

  final FavoriteApiService favoriteApi;
  final TmdbMovieService tmdbApi;
  final SessionGuard sessionGuard;
  final String accountId;

  /// 현재 세션의 요청이 `AUTH401_2/3/4`를 받았을 때 8주차의 세션 정리를 요청한다.
  final Future<void> Function()? onSessionExpired;

  /// TMDB 보충 요청을 한 번에 몇 개까지 보낼지.
  final int enrichmentConcurrency;

  LoadPhase phase = LoadPhase.idle;
  List<FavoriteListItem> items = const [];
  String? errorMessage;
  int _refreshGeneration = 0;

  /// 영화 정보를 다시 조회하는 중인 카드의 movieId.
  final Set<int> _retryingMovieIds = {};
  bool isRetrying(int movieId) => _retryingMovieIds.contains(movieId);

  /// 즐겨찾기 목록을 다시 조회하고 TMDB 영화 정보를 최대 5개씩 보충한다.
  Future<void> refresh() async {
    final sessionGeneration = sessionGuard.generation;
    if (!sessionGuard.isCurrent(sessionGeneration, accountId) || isDisposed) {
      return;
    }
    final refreshGeneration = ++_refreshGeneration;
    bool isStale() =>
        !sessionGuard.isCurrent(sessionGeneration, accountId) ||
        refreshGeneration != _refreshGeneration ||
        isDisposed;

    phase = LoadPhase.loading;
    errorMessage = null;
    notifyIfAlive();
    try {
      final favorites = await favoriteApi.fetchMyFavorites();
      if (isStale()) return;
      final enriched = await mapBounded(favorites, enrichmentConcurrency, (
        favorite,
      ) async {
        // 카드 하나의 실패가 전체 실패가 되지 않도록 실패를 결과로 바꾼다.
        try {
          final movie = await tmdbApi.fetchMovieDetail(favorite.movieId);
          return FavoriteListItem(favorite: favorite, movie: movie);
        } catch (_) {
          return FavoriteListItem(
            favorite: favorite,
            errorMessage: '영화 정보를 불러오지 못했습니다.',
          );
        }
      });
      if (isStale()) return;
      items = enriched;
      phase = items.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } on DioException catch (error) {
      if (isStale()) return;
      // 네트워크 실패·403 등은 로그아웃하지 않고 다시 시도할 수 있게 둔다.
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
      if (isSessionExpiredCode(apiErrorCode(error))) {
        // 현재 세션의 토큰이 만료·무효(AUTH401_2/3/4)일 때만 세션을 한 번 정리한다.
        // signedOut이 되면 Router가 /login으로 보낸다.
        await onSessionExpired?.call();
      }
    } catch (_) {
      if (isStale()) return;
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
    } finally {
      if (!isStale()) notifyIfAlive();
    }
  }

  /// 영화 정보를 가져오지 못한 카드 한 장만 TMDB에서 다시 조회한다.
  /// 다른 카드는 그대로 둔다.
  Future<void> retryMovie(int movieId) async {
    if (phase != LoadPhase.ready || _retryingMovieIds.contains(movieId)) return;
    final sessionGeneration = sessionGuard.generation;
    if (!sessionGuard.isCurrent(sessionGeneration, accountId) || isDisposed) {
      return;
    }
    final refreshGeneration = _refreshGeneration;
    _retryingMovieIds.add(movieId);
    notifyIfAlive();

    TmdbMovieDto? movie;
    try {
      movie = await tmdbApi.fetchMovieDetail(movieId);
    } catch (_) {
      movie = null; // 다시 실패하면 placeholder 카드를 그대로 둔다.
    }
    _retryingMovieIds.remove(movieId);
    // 그 사이 세션이 바뀌었거나 목록 전체를 다시 조회했다면 이 결과는 버린다.
    if (!sessionGuard.isCurrent(sessionGeneration, accountId) ||
        refreshGeneration != _refreshGeneration ||
        isDisposed) {
      return;
    }
    final found = movie;
    if (found != null) {
      items = [
        for (final item in items)
          if (item.favorite.movieId == movieId)
            FavoriteListItem(favorite: item.favorite, movie: found)
          else
            item,
      ];
    }
    notifyIfAlive();
  }
}
