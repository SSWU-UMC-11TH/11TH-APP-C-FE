import 'package:flutter/foundation.dart';

import '../data/models/rating_dto.dart';
import '../data/models/rating_with_movie.dart';
import '../data/models/tmdb_movie_dto.dart';

/// 현재 로그인 세션에서 등록한 평점 목록 (메모리 전용).
///
/// v7에는 토큰 기반 "내 평점 전체 목록" GET이 없고, 로그인·내 정보 응답에 memberId도 없습니다.
/// 그래서 등록 응답으로 받은 Rating만 보관해 수정·삭제합니다.
/// 앱 재시작 뒤 기존 내 평점 전체 복원은 API 계약 확인 전까지 지원하지 않습니다.
///
/// 항목은 AuthViewModel.sessionVersion과 함께 저장합니다.
/// 로그아웃·만료·다른 계정 로그인으로 버전이 바뀌면 이전 세션의 평점은 보이지 않습니다.
class SessionRatings extends ChangeNotifier {
  int? _sessionVersion;
  List<RatingWithMovie> _items = const [];

  List<RatingWithMovie> itemsFor(int sessionVersion) =>
      sessionVersion == _sessionVersion ? _items : const [];

  void add(int sessionVersion, RatingDto rating, TmdbMovieDto? movie) {
    if (sessionVersion != _sessionVersion) {
      _sessionVersion = sessionVersion;
      _items = const [];
    }
    _items = [
      RatingWithMovie(rating: rating, movie: movie),
      ..._items.where((e) => e.rating.ratingId != rating.ratingId),
    ];
    notifyListeners();
  }

  /// 수정 응답의 Rating으로 같은 ratingId 항목을 교체합니다. (영화 정보는 유지)
  void replace(int sessionVersion, RatingDto rating) {
    if (sessionVersion != _sessionVersion) return;
    _items = [
      for (final entry in _items)
        entry.rating.ratingId == rating.ratingId
            ? RatingWithMovie(rating: rating, movie: entry.movie)
            : entry,
    ];
    notifyListeners();
  }

  void remove(int sessionVersion, int ratingId) {
    if (sessionVersion != _sessionVersion) return;
    _items = _items.where((e) => e.rating.ratingId != ratingId).toList();
    notifyListeners();
  }
}
