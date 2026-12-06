import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/models/tmdb_movie_page.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

/// [9주차] 영화 목록(Discover)과 영화 검색(Search)의 page 상태를 담당하는 ViewModel.
///
/// 5주차의 "Discover 최대 30개 수집" 대신, 첫 page만 불러오고 "더 보기"를 누를 때마다
/// 한 page씩 이어 붙인다. 영화 목록과 검색 화면은 이 클래스를 각자 별도 인스턴스로 쓴다.
///
/// | 상태값 | 역할 |
/// | movies | 현재 표시 중인 영화 목록 |
/// | nextPage | 다음에 요청할 page. 실패하면 그대로 둔다 |
/// | totalPages | 서버 total_pages와 TMDB 최대 500 중 작은 값 |
/// | hasMore | 다음 요청 가능 여부 |
/// | isLoadingMore | 지금 다음 page를 요청 중인지 |
/// | loadMoreError | 기존 목록을 지우지 않고 하단에 보여줄 오류 |
/// | _requestGeneration | 조건(장르·검색어)이 바뀌었는지 검사 |
class PagedMoviesViewModel extends ChangeNotifier with SafeNotify {
  PagedMoviesViewModel({required this.tmdbApi});

  final TmdbMovieService tmdbApi;

  LoadPhase phase = LoadPhase.idle;
  final List<TmdbMovieDto> movies = [];
  int nextPage = 1;
  int totalPages = 1;

  /// TMDB의 page는 1~500까지다. total_pages가 500보다 커도 501은 요청하지 않는다.
  static const maxTmdbPage = 500;
  bool isLoadingMore = false;
  bool get hasMore => nextPage <= totalPages;
  String? errorMessage;
  String? loadMoreError;
  int _requestGeneration = 0;

  /// 현재 장르와 검색어. 검색어가 있으면 Search, 없으면 Discover를 호출한다.
  /// [5주차 Challenge] 장르 다중 선택을 유지하므로 genreId 대신 genreIds(List)를 쓴다.
  ({List<int>? genreIds, String query}) _condition = (genreIds: null, query: '');

  /// 장르·검색어가 바뀌었거나 새로고침할 때: 목록·page·추가 로딩 상태를 모두 비우고
  /// 새 조건의 첫 page를 요청한다. generation을 올려 이전 조건의 늦은 응답을 버린다.
  Future<void> loadInitial({List<int>? genreIds, String query = ''}) async {
    if (isDisposed) return;
    _condition = (
      genreIds: (genreIds == null || genreIds.isEmpty) ? null : [...genreIds],
      query: query.trim(),
    );
    final generation = ++_requestGeneration;
    phase = LoadPhase.loading;
    errorMessage = null;
    loadMoreError = null;
    isLoadingMore = false;
    movies.clear();
    nextPage = 1;
    totalPages = 1;
    notifyIfAlive();
    try {
      final page = await _fetchPage(1, _condition);
      if (generation != _requestGeneration || isDisposed) return;
      _applyFirstPage(page);
    } catch (_) {
      if (generation != _requestGeneration || isDisposed) return;
      phase = LoadPhase.error;
      errorMessage = _condition.query.isEmpty
          ? '영화 목록을 불러오지 못했습니다.'
          : '검색 결과를 불러오지 못했습니다.';
    } finally {
      if (generation == _requestGeneration && !isDisposed) notifyIfAlive();
    }
  }

  /// 다음 page를 기존 목록 아래에 이어 붙인다.
  /// 실패해도 nextPage를 올리지 않아 같은 page를 다시 요청할 수 있다.
  Future<void> loadNextPage() async {
    if (isDisposed || isLoadingMore || !hasMore || phase != LoadPhase.ready) {
      return;
    }
    final generation = _requestGeneration;
    final pageToLoad = nextPage;
    isLoadingMore = true;
    loadMoreError = null;
    notifyIfAlive();
    try {
      final page = await _fetchPage(pageToLoad, _condition);
      if (generation != _requestGeneration || isDisposed) return;
      _appendPage(page);
    } catch (_) {
      if (generation != _requestGeneration || isDisposed) return;
      loadMoreError = '다음 페이지를 불러오지 못했습니다. 같은 페이지를 다시 요청합니다.';
    } finally {
      if (generation == _requestGeneration && !isDisposed) {
        isLoadingMore = false;
        notifyIfAlive();
      }
    }
  }

  Future<TmdbMoviePageDto> _fetchPage(
    int page,
    ({List<int>? genreIds, String query}) condition,
  ) async {
    final result = condition.query.isNotEmpty
        ? await tmdbApi.searchMovies(page: page, query: condition.query)
        : await tmdbApi.discoverMovies(
            page: page,
            genreIds: condition.genreIds,
          );
    if (result.page != page || result.page < 1 || result.totalPages < 0) {
      throw const FormatException('TMDB page metadata is inconsistent.');
    }
    return result;
  }

  // 첫 page 성공 → 기존 목록을 교체한다.
  void _applyFirstPage(TmdbMoviePageDto page) {
    movies
      ..clear()
      ..addAll(_dedupe(page.results));
    totalPages = page.totalPages > maxTmdbPage ? maxTmdbPage : page.totalPages;
    nextPage = page.page + 1;
    phase = movies.isEmpty ? LoadPhase.empty : LoadPhase.ready;
  }

  // 다음 page 성공 → 같은 movieId를 제외하고 append, 성공했을 때만 nextPage를 올린다.
  void _appendPage(TmdbMoviePageDto page) {
    movies.addAll(_dedupe(page.results));
    totalPages = page.totalPages > maxTmdbPage ? maxTmdbPage : page.totalPages;
    nextPage = page.page + 1;
  }

  /// TMDB는 page가 바뀌어도 같은 영화가 다시 내려올 수 있다.
  /// 이미 가진 movieId를 Set으로 만들어 중복을 제외한다.
  List<TmdbMovieDto> _dedupe(List<TmdbMovieDto> incoming) {
    final seen = movies.map((movie) => movie.id).toSet();
    return incoming
        .where((movie) => seen.add(movie.id))
        .toList(growable: false);
  }
}
