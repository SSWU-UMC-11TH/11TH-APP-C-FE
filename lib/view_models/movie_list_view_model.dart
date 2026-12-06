import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/genre_preference.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../data/services/tmdb_movie_service.dart';
import 'paged_movies_view_model.dart';

/// 영화 목록 화면의 장르 담당 ViewModel.
/// 9주차: 5주차의 "Discover 최대 30개 수집"을 없애고, 영화 목록은 [PagedMoviesViewModel]이
/// 첫 page + 더 보기로 불러옵니다. 이 ViewModel은 장르 목록·선택 장르·장르 저장만 관리합니다.
class MovieListViewModel extends ChangeNotifier with SafeNotify {
  MovieListViewModel(
    this._service,
    this.paged, {
    GenrePreference? genrePreference,
  }) : _genrePreference = genrePreference ?? GenrePreference();

  final TmdbMovieService _service;
  final PagedMoviesViewModel paged;
  final GenrePreference _genrePreference;

  List<TmdbGenreDto> genres = const [];

  /// null이면 "전체" (with_genres를 보내지 않음)
  int? selectedGenreId;

  /// 화면 진입 시 1회: 저장된 장르로 첫 page를 바로 요청하고, 장르 목록도 함께 불러옵니다.
  Future<void> loadInitial() async {
    int? savedGenreId;
    try {
      savedGenreId = await _genrePreference.readGenreId();
    } catch (error) {
      debugPrint('[MovieListViewModel] 저장된 장르 읽기 실패: $error');
    }
    if (isDisposed) return;
    selectedGenreId = savedGenreId;
    notifyIfAlive();
    paged.loadInitial(genreId: savedGenreId);
    await _loadGenres();
  }

  Future<void> _loadGenres() async {
    try {
      final loaded = await _service.fetchGenres();
      if (isDisposed) return;
      genres = loaded;
      // 저장된 장르가 지금 TMDB 장르 목록에 없다면 "전체"로 다시 불러옵니다.
      final id = selectedGenreId;
      if (id != null && !loaded.any((g) => g.id == id)) {
        selectGenre(null);
        return;
      }
      notifyIfAlive();
    } catch (error) {
      // 장르 목록 실패는 영화 목록과 별개입니다. ("전체"만 보여줌)
      debugPrint('[MovieListViewModel] 장르 목록 실패: $error');
    }
  }

  /// 장르 Chip 선택 → 이전 목록을 비우고 첫 page부터 다시 조회합니다.
  /// 요청 중에 바꿔도 PagedMoviesViewModel의 generation이 이전 장르의 늦은 응답을 버립니다.
  void selectGenre(int? genreId) {
    if (isDisposed) return;
    selectedGenreId = genreId;
    notifyIfAlive();
    _saveSelectedGenre(genreId);
    paged.loadInitial(genreId: genreId);
  }

  /// 오류 화면의 "다시 시도": 장르 목록도 비었다면 같이 다시 불러옵니다.
  Future<void> retry() async {
    paged.loadInitial(genreId: selectedGenreId);
    if (genres.isEmpty) await _loadGenres();
  }

  /// 장르 저장이 실패해도 목록 조회에는 영향이 없도록 여기서 오류를 처리합니다. (4주차 기능 유지)
  Future<void> _saveSelectedGenre(int? genreId) async {
    try {
      await _genrePreference.saveGenreId(genreId);
    } catch (error) {
      debugPrint('[MovieListViewModel] 장르 저장 실패: $error');
    }
  }
}
