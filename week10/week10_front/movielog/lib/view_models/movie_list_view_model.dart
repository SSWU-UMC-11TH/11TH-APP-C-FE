import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../data/services/tmdb_movie_service.dart';

/// 영화 목록 화면의 장르 필터 상태를 담당하는 ViewModel.
///
/// - Genre API로 장르 Chip 목록을 만든다.
/// - 지금 선택한 장르(여러 개 가능)를 보관한다.
///
/// [9주차] 5주차의 "Discover 최대 30개 수집"은 `PagedMoviesViewModel`(더 보기)로 대체했다.
/// 영화 목록·page 상태는 그쪽이 맡고, 이 클래스에는 장르 목록과 선택 상태만 남긴다.
class MovieListViewModel extends ChangeNotifier with SafeNotify {
  MovieListViewModel(this._service);

  final TmdbMovieService _service;

  List<TmdbGenreDto> genres = const [];

  /// [5주차 Challenge] 여러 장르를 고를 수 있도록 목록으로 둔다. null이면 '전체'.
  List<int>? selectedGenreIds;

  bool _isLoadingGenres = false;

  /// 장르 Chip 목록을 불러온다. 이미 불러왔으면 다시 요청하지 않는다.
  ///
  /// 실패해도 '전체' 목록은 볼 수 있으므로 오류 화면을 띄우지 않고,
  /// 목록을 다시 시도할 때 함께 다시 불러온다.
  Future<void> loadGenres() async {
    if (_isLoadingGenres || genres.isNotEmpty || isDisposed) return;
    _isLoadingGenres = true;
    try {
      final result = await _service.fetchGenres();
      if (isDisposed) return;
      genres = result;
      notifyIfAlive();
    } catch (_) {
      // 장르를 불러오지 못하면 Chip에는 '전체'만 보인다.
    } finally {
      _isLoadingGenres = false;
    }
  }

  /// 장르 Chip(하나) 또는 BottomSheet(여러 개)에서 장르를 고르면 호출한다.
  /// 빈 목록·null은 '전체'다.
  ///
  /// 선택이 실제로 바뀌었으면 true를 돌려준다. 같은 조건을 다시 고르면 false다.
  bool selectGenres(List<int>? genreIds) {
    final normalized = (genreIds == null || genreIds.isEmpty)
        ? null
        : ([...genreIds]..sort());
    if (listEquals(normalized, selectedGenreIds)) return false;
    selectedGenreIds = normalized;
    notifyIfAlive();
    return true;
  }
}
