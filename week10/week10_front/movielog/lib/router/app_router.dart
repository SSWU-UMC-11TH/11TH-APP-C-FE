import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/session/session_guard.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/app_info_service.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/member_api_service.dart';
import '../data/services/rating_api_service.dart';
import '../data/services/sign_up_service.dart';
import '../data/services/tmdb_movie_service.dart';
import '../screens/about_screen.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/main_screen.dart';
import '../screens/movie_detail_loader.dart';
import '../screens/movie_list_screen.dart';
import '../screens/movie_search_screen.dart';
import '../screens/my_page_screen.dart';
import '../screens/my_ratings_screen.dart';
import '../screens/register_screen.dart';
import '../screens/splash_screen.dart';
import '../theme/app_theme.dart';
import '../view_models/about_view_model.dart';
import '../view_models/auth_view_model.dart';
import '../view_models/edit_profile_view_model.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/movie_home_view_model.dart';
import '../view_models/movie_list_view_model.dart';
import '../view_models/my_ratings_view_model.dart';
import '../view_models/paged_movies_view_model.dart';
import '../view_models/session_rating_store.dart';
import '../view_models/sign_up_view_model.dart';
import '../widgets/movielog_button.dart';

/// [8주차] 인증 상태와 가려는 경로만 보고 보낼 곳을 정한다.
///
/// 상태만 읽고 판단한다. API 호출 같은 비동기 작업은 하지 않는다.
/// null을 반환하면 가려던 경로로 그대로 간다.
String? authRedirect(AuthStatus status, String location) {
  const publicPaths = {'/login', '/register'};
  final atStart = location == '/start';
  final atPublic = publicPaths.contains(location);

  return switch (status) {
    // 토큰 확인 중 또는 확인 실패(재시도 버튼): 스플래시 화면 유지
    AuthStatus.initializing ||
    AuthStatus.retryRequired =>
      atStart ? null : '/start',
    // 로그아웃 또는 로그인 요청 중: 공개 화면만 허용
    AuthStatus.signedOut ||
    AuthStatus.authenticating =>
      atPublic ? null : '/login',
    // 로그인됨: 스플래시와 로그인·회원가입 화면은 홈으로 보낸다.
    AuthStatus.signedIn => (atStart || atPublic) ? '/home' : null,
  };
}

class AppRouter {
  AppRouter._();

  /// [6주차] root Navigator를 가리키는 키. 클래스에서 한 번만 선언한다.
  static final rootNavigatorKey = GlobalKey<NavigatorState>();

  /// [8주차] redirect가 인증 상태를 읽어야 하므로 `static final router` 대신
  /// AuthViewModel 인스턴스를 받아 Router를 만든다. (앱에서 한 번만 호출한다)
  static GoRouter createRouter(AuthViewModel authViewModel) {
    return GoRouter(
      initialLocation: '/start',
      // GoRouter 전체가 사용할 root Navigator로 등록한다.
      navigatorKey: rootNavigatorKey,
      // 인증 상태가 바뀌면 redirect를 다시 실행한다.
      // 이 연결이 없으면 redirect는 사용자가 이동할 때만 호출된다.
      refreshListenable: authViewModel,
      redirect: (context, state) {
        return authRedirect(authViewModel.status, state.uri.path);
      },
      routes: [
        GoRoute(
          path: '/start', // 스플래시: 토큰 확인 중 / 확인 실패 시 재시도
          builder: (context, state) {
            final auth = context.watch<AuthViewModel>();
            return SplashScreen(
              message: auth.message,
              onRetry: auth.status == AuthStatus.retryRequired
                  ? auth.restoreSession
                  : null,
            );
          },
        ),
        GoRoute(
          path: '/login', // [8주차] 새로 추가한 로그인 Route
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          // [6주차] 회원가입 화면 전용 ViewModel. Service는 앱 최상단에서 가져온다.
          builder: (context, state) => ChangeNotifierProvider<SignUpViewModel>(
            create: (context) => SignUpViewModel(
              context.read<SignUpService>(),
            ),
            child: const RegisterScreen(),
          ),
        ),

        // [9주차] 영화 검색. 상세처럼 Shell 바깥(최상위)에 두어 하단 NavigationBar를 가린다.
        // 정적인 `search`를 동적인 `:movieId`보다 먼저 등록한다.
        // 순서가 바뀌면 `search`가 영화 ID로 해석된다.
        GoRoute(
          path: '/movies/search',
          // 영화 목록과는 별도의 PagedMoviesViewModel 인스턴스를 쓴다.
          builder: (context, state) =>
              ChangeNotifierProvider<PagedMoviesViewModel>(
            create: (context) => PagedMoviesViewModel(
              tmdbApi: context.read<TmdbMovieService>(),
            ),
            child: MovieSearchScreen(
              onOpenMovie: (movie) async {
                await context.push('/movies/${movie.id}', extra: movie);
              },
            ),
          ),
        ),

        // 상세 화면은 Shell 바깥(최상위)에 둔다.
        // → 어느 탭에서 push해도 전체 화면으로 열리고, pop 하면 원래 탭으로 돌아온다.
        // [7주차] movieId는 URL 식별자로만 쓰고, 화면에 넘길 TmdbMovieDto는 state.extra에서 꺼낸다.
        // extra가 없으면(직접 접근·Deep Link) MovieDetailLoader가 TMDB에서 다시 조회한다.
        GoRoute(
          path: '/movies/:movieId',
          builder: (context, state) {
            // Route path의 ':movieId'와 Key 이름이 같아야 한다. (TMDB id)
            final id = int.tryParse(state.pathParameters['movieId'] ?? '');
            if (id == null || id < 1) {
              return const Scaffold(
                body: Center(child: Text('영화 ID가 올바르지 않습니다.')),
              );
            }

            // [9주차] 즐겨찾기는 사용자별 상태다. 내 정보가 준비되고 현재 세션과
            // 일치할 때까지 로딩을 보여 준다.
            final auth = context.watch<AuthViewModel>();
            final member = auth.member;
            // build 중에 값만 읽는다. (SessionGuard는 알림을 보내지 않으므로 구독하지 않는다)
            final guard = Provider.of<SessionGuard>(context, listen: false);
            if (member == null || guard.accountId != member.email) {
              return _MemberPendingScreen(auth: auth);
            }

            final extra = state.extra;
            return ChangeNotifierProvider<FavoriteDetailViewModel>(
              // 계정이나 세션이 바뀌면 이전 사용자의 ViewModel을 버리고 새로 만든다.
              // 닉네임 수정이나 build 재실행으로는 key가 바뀌지 않는다.
              key: ValueKey('${member.email}:${guard.generation}'),
              create: (context) => FavoriteDetailViewModel(
                movieId: id,
                favoriteApi: context.read<FavoriteApiService>(),
                sessionGuard: guard,
                accountId: member.email,
                // 현재 세션의 AUTH401_2/3/4만 8주차의 세션 정리로 이어진다.
                onSessionExpired: auth.expireSession,
              ),
              child: MovieDetailLoader(
                movieId: id,
                initialMovie:
                    extra is TmdbMovieDto && extra.id == id ? extra : null,
              ),
            );
          },
        ),

        // [3주차 Challenge] 탭마다 독립 Navigator를 두어 탭별 상태를 보존한다.
        // [8주차] 세 탭을 감싸는 MainScreen이 처음 열릴 때 내 정보를 한 번 불러온다.
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return MainScreen(navigationShell: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/home',
                  // [5주차] 화면마다 ViewModel을 하나씩 만든다.
                  // create는 한 번만 실행되므로 Popular 요청도 build마다 반복되지 않는다.
                  builder: (context, state) =>
                      ChangeNotifierProvider<MovieHomeViewModel>(
                    create: (context) => MovieHomeViewModel(
                      context.read<TmdbMovieService>(),
                    )..loadPopular(),
                    child: const HomeScreen(),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/movies',
                  // [5주차] 선택한 장르는 URL이 아니라 MovieListViewModel이 가진다.
                  // [9주차] 영화 목록·page 상태는 PagedMoviesViewModel이 맡는다. (더 보기)
                  // 검색 화면도 같은 클래스를 쓰지만 인스턴스는 따로 만든다.
                  builder: (context, state) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider<MovieListViewModel>(
                        create: (context) => MovieListViewModel(
                          context.read<TmdbMovieService>(),
                        )..loadGenres(),
                      ),
                      ChangeNotifierProvider<PagedMoviesViewModel>(
                        create: (context) => PagedMoviesViewModel(
                          tmdbApi: context.read<TmdbMovieService>(),
                        )..loadInitial(),
                      ),
                    ],
                    // [Challenge] 무한 스크롤. "더 보기" 버튼으로 확인하려면
                    // MovieListScreen(infiniteScroll: false)로 바꾼다.
                    child: const MovieListScreen(),
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/my',
                  builder: (context, state) => const MyPageScreen(),
                  routes: [
                    GoRoute(
                      path: 'ratings', // 최종 경로: /my/ratings
                      // [6주차] Shell(탭)의 Navigator가 아니라 root Navigator 위에 push해
                      // 하단 NavigationBar를 가린다.
                      parentNavigatorKey: rootNavigatorKey,
                      // [8주차] 7주차까지 쓰던 memberId 대신 토큰 기반 Service를 사용한다.
                      // 목록은 현재 세션에서 등록한 평점(SessionRatingStore)이다.
                      builder: (context, state) =>
                          ChangeNotifierProvider<MyRatingsViewModel>(
                        create: (context) => MyRatingsViewModel(
                          context.read<RatingApiService>(),
                          context.read<TmdbMovieService>(),
                          context.read<SessionRatingStore>(),
                          context.read<AuthViewModel>(),
                        )..load(),
                        child: const MyRatingsScreen(),
                      ),
                    ),
                    // [9주차] 내 즐겨찾기. 최종 경로: /my/favorites
                    GoRoute(
                      path: 'favorites',
                      // root Navigator 위에 push해 하단 NavigationBar를 가린다.
                      parentNavigatorKey: rootNavigatorKey,
                      builder: (context, state) {
                        final auth = context.watch<AuthViewModel>();
                        final member = auth.member;
                        final guard = Provider.of<SessionGuard>(
                          context,
                          listen: false,
                        );
                        // 내 정보가 아직 없거나 현재 세션과 일치하지 않으면
                        // 로딩이나 오류 안내를 보여 준다.
                        if (member == null || guard.accountId != member.email) {
                          return _MemberPendingScreen(
                            auth: auth,
                            title: '내 즐겨찾기',
                          );
                        }
                        // 즐겨찾기 API에는 memberId를 보내지 않고 JWT로 사용자를 구분한다.
                        // email은 화면 쪽 세션 구분에만 사용한다.
                        return ChangeNotifierProvider<FavoritesViewModel>(
                          // 계정이나 세션이 바뀌면 이전 사용자의 목록을 가진 ViewModel을
                          // 버리고 새로 만든다.
                          key: ValueKey('${member.email}:${guard.generation}'),
                          create: (context) => FavoritesViewModel(
                            favoriteApi: context.read<FavoriteApiService>(),
                            tmdbApi: context.read<TmdbMovieService>(),
                            sessionGuard: guard,
                            accountId: member.email,
                            onSessionExpired: auth.expireSession,
                          ),
                          child: FavoritesScreen(
                            onOpenMovie: (movie) async {
                              await context.push(
                                '/movies/${movie.id}',
                                extra: movie,
                              );
                            },
                          ),
                        );
                      },
                    ),
                    // [10주차] 앱 정보(TMDB 출처·버전). 최종 경로: /my/about
                    GoRoute(
                      path: 'about',
                      // root Navigator 위에 push해 하단 NavigationBar를 가린다.
                      parentNavigatorKey: rootNavigatorKey,
                      builder: (context, state) =>
                          ChangeNotifierProvider<AboutViewModel>(
                        create: (_) => AboutViewModel(AppInfoService())..load(),
                        child: const AboutScreen(),
                      ),
                    ),
                    // [8주차] 프로필 수정. 최종 경로: /my/profile/edit
                    GoRoute(
                      path: 'profile/edit',
                      parentNavigatorKey: rootNavigatorKey,
                      builder: (context, state) {
                        final auth = context.watch<AuthViewModel>();
                        // 내 정보가 아직 없으면 수정 화면 대신 로딩·재시도를 보여준다.
                        if (auth.member == null) {
                          return Scaffold(
                            appBar: AppBar(
                              centerTitle: true,
                              title: const Text(
                                '프로필 수정',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            body: Center(
                              child: auth.memberStatus == MemberLoadStatus.error
                                  ? MovieLogButton(
                                      label: '다시 시도',
                                      onPressed: () =>
                                          auth.loadMember(force: true),
                                    )
                                  : const CircularProgressIndicator(),
                            ),
                          );
                        }
                        // 프로필 수정 화면에서만 쓰는 ViewModel이므로 Route에서 연결한다.
                        return ChangeNotifierProvider<EditProfileViewModel>(
                          create: (context) => EditProfileViewModel(
                            context.read<MemberApiService>(),
                            auth,
                          ),
                          child: const EditProfileScreen(),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// [9주차] 사용자별 화면(영화 상세의 즐겨찾기·내 즐겨찾기)을 열기 전,
/// 내 정보가 준비되고 현재 세션과 일치할 때까지 보여 주는 화면.
///
/// 내 정보 로딩이 실패했으면 CircularProgressIndicator만 계속 보여 주지 않고
/// 다시 조회할 수 있게 한다.
class _MemberPendingScreen extends StatelessWidget {
  const _MemberPendingScreen({required this.auth, this.title});

  final AuthViewModel auth;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    final failed =
        auth.member == null && auth.memberStatus == MemberLoadStatus.error;

    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: title == null
            ? null
            : Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
      ),
      body: Center(
        child: failed
            ? MovieLogButton(
                label: '내 정보 다시 조회',
                onPressed: () => auth.loadMember(force: true),
              )
            : const CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}
