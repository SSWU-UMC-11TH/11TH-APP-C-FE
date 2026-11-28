import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:movielog/core/network/api_error.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/core/utils/map_bounded.dart';
import 'package:movielog/core/utils/safe_notify.dart';
import 'package:movielog/data/models/favorite_list_item.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/service/favorite_api_service.dart';
import 'package:movielog/data/service/tmdb_movie_service.dart';
import 'package:movielog/view_models/load_phase.dart';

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

  // TMDB 공개 영화 정보만 보관합니다(사용자별 즐겨찾기와 섞지 않음).
  final Map<int, TmdbMovieDto> _movieCache = {};
  int _refreshGeneration = 0;

  bool _alive(int generation) =>
      !isDisposed && sessionGuard.isCurrent(generation, accountId);

  /// silent: 이미 목록이 보이는 상태에서 화면을 비우지 않고 다시 조회합니다.
  Future<void> refresh({bool silent = false}) async {
    final sessionGen = sessionGuard.generation;
    if (!_alive(sessionGen)) return;
    final myRefresh = ++_refreshGeneration;
    bool current() => _alive(sessionGen) && myRefresh == _refreshGeneration;

    if (!silent || phase != LoadPhase.ready) phase = LoadPhase.loading;
    errorMessage = null;
    notifyIfAlive();
    try {
      final favorites = await favoriteApi.fetchMyFavorites();
      if (!current()) return;

      // 한 번에 최대 5개씩 TMDB 정보를 보충. 1건 실패가 전체를 비우지 않음
      final enriched = await mapBounded(favorites, enrichmentConcurrency,
          (favorite) async {
        try {
          final movie = _movieCache[favorite.movieId] ??
              await tmdbApi.fetchMovieDetail(favorite.movieId);
          _movieCache[favorite.movieId] = movie;
          return FavoriteListItem(favorite: favorite, movie: movie);
        } catch (_) {
          return FavoriteListItem(
            favorite: favorite,
            errorMessage: '영화 정보를 불러오지 못했습니다.',
          );
        }
      });
      if (!current()) return;

      items = enriched;
      phase = items.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } on DioException catch (error) {
      if (!current()) return;
      if (isSessionExpiredCode(apiErrorCode(error))) {
        await onSessionExpired();
        return;
      }
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
    } catch (_) {
      if (!current()) return;
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
    } finally {
      if (current()) notifyIfAlive();
    }
  }

  /// 영화 정보를 못 가져온 카드 하나만 다시 조회합니다.
  Future<void> retryMovie(int movieId) async {
    final gen = sessionGuard.generation;
    if (!_alive(gen)) return;
    try {
      final movie = await tmdbApi.fetchMovieDetail(movieId);
      if (!_alive(gen)) return;
      _movieCache[movieId] = movie;
      items = [
        for (final item in items)
          item.favorite.movieId == movieId
              ? FavoriteListItem(favorite: item.favorite, movie: movie)
              : item,
      ];
      notifyIfAlive();
    } catch (_) {
      // 실패한 카드는 그대로 두고 다시 누를 수 있게 둡니다.
    }
  }
}
