import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/session/session_guard.dart';
import '../data/models/member_info.dart';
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
import '../view_models/auth_view_model.dart';
import '../view_models/about_view_model.dart';
import '../view_models/edit_profile_view_model.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/movie_home_view_model.dart';
import '../view_models/movie_list_view_model.dart';
import '../view_models/my_ratings_view_model.dart';
import '../view_models/paged_movies_view_model.dart';
import '../view_models/session_ratings.dart';
import '../view_models/sign_up_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movielog_button.dart';

/// 인증 상태에 따라 갈 수 있는 화면을 정합니다. (상태만 읽고, 비동기 작업은 하지 않습니다)
String? authRedirect(AuthStatus status, String location) {
  const publicPaths = {'/login', '/register'};
  final atStart = location == '/start';
  final atPublic = publicPaths.contains(location);

  return switch (status) {
    // 토큰 확인 중 / 확인 실패(재시도): Splash 유지 → 보호 화면이 잠깐 보이지 않습니다.
    AuthStatus.initializing ||
    AuthStatus.retryRequired =>
      atStart ? null : '/start',
    // 로그아웃 / 로그인 요청 중: 로그인·회원가입만 허용
    AuthStatus.signedOut ||
    AuthStatus.authenticating =>
      atPublic ? null : '/login',
    // 로그인됨: Splash·로그인·회원가입은 홈으로
    AuthStatus.signedIn => (atStart || atPublic) ? '/home' : null,
  };
}

class AppRouter {
  AppRouter._();

  // root Navigator를 가리키는 키. 하단 탭(ShellRoute) 위에 화면을 띄울 때 씁니다.
  static final rootNavigatorKey = GlobalKey<NavigatorState>();

  /// Router는 앱이 살아있는 동안 한 번만 만듭니다. (_MovieLogRouterApp.initState)
  static GoRouter createRouter(AuthViewModel authViewModel) => GoRouter(
    initialLocation: '/start',
    navigatorKey: rootNavigatorKey,
    // 인증 상태가 바뀌면 redirect를 다시 실행합니다. (로그인·로그아웃·만료 이동을 한 곳에서)
    refreshListenable: authViewModel,
    redirect: (context, state) =>
        authRedirect(authViewModel.status, state.uri.path),
    routes: [
      GoRoute(
        path: '/start', // Splash: 토큰 확인 중 / 확인 실패 시 재시도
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
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => ChangeNotifierProvider<SignUpViewModel>(
          create: (context) => SignUpViewModel(
            context.read<SignUpService>(),
          ),
          child: const RegisterScreen(),
        ),
      ),
      // 상세 화면은 NavigationBar 없이 탭 화면 위에 push로 쌓입니다.
      // 정적인 /movies/search를 동적인 /movies/:movieId보다 먼저 등록합니다.
      // (순서가 바뀌면 'search'가 영화 ID로 해석됩니다)
      GoRoute(
        path: '/movies/search',
        builder: (context, state) => ChangeNotifierProvider<PagedMoviesViewModel>(
          // 영화 목록과 별도의 인스턴스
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
      GoRoute(
        path: '/movies/:movieId',
        builder: (context, state) {
          // movieId는 URL 식별자로만 쓰고, 화면에 넘길 DTO는 extra에서 꺼냅니다.
          final id = int.tryParse(state.pathParameters['movieId'] ?? '');
          if (id == null || id < 1) {
            return const _MessageScaffold(
              title: '영화 상세',
              message: '영화 ID가 올바르지 않습니다.',
            );
          }
          final extra = state.extra;
          // 9주차: 내 정보가 준비되고 현재 세션과 일치할 때만 즐겨찾기 ViewModel을 만듭니다.
          return _MemberGate(
            title: '영화 상세',
            builder: (context, member, guard) =>
                ChangeNotifierProvider<FavoriteDetailViewModel>(
              // 계정이나 세션이 바뀌면 새 ViewModel을 만듭니다.
              key: ValueKey('${member.email}:${guard.generation}'),
              create: (context) => FavoriteDetailViewModel(
                movieId: id,
                favoriteApi: context.read<FavoriteApiService>(),
                sessionGuard: guard,
                accountId: member.email,
                onSessionExpired: context.read<AuthViewModel>().expireSession,
              ),
              child: MovieDetailLoader(
                movieId: id,
                // 목록에서 넘긴 DTO (직접 접근·Deep Link면 null → id로 다시 조회)
                initialMovie:
                    extra is TmdbMovieDto && extra.id == id ? extra : null,
              ),
            ),
          );
        },
      ),
      ShellRoute(
        builder: (context, state, child) {
          return MainScreen(
            currentIndex: indexFromLocation(state.uri.path),
            child: child,
          );
        },
        routes: [
          // 화면(페이지)마다 ViewModel을 하나씩 만들고,
          // 공용 TmdbMovieService는 최상단 MultiProvider에서 꺼내 씁니다.
          GoRoute(
            path: '/home',
            builder: (context, state) =>
                ChangeNotifierProvider<MovieHomeViewModel>(
              create: (context) => MovieHomeViewModel(
                context.read<TmdbMovieService>(),
              )..loadPopular(),
              child: const HomeScreen(),
            ),
          ),
          GoRoute(
            path: '/movies',
            // 9주차: 영화 목록은 PagedMoviesViewModel(첫 page + 더 보기),
            // 장르는 MovieListViewModel이 담당합니다.
            builder: (context, state) => MultiProvider(
              providers: [
                ChangeNotifierProvider<PagedMoviesViewModel>(
                  create: (context) => PagedMoviesViewModel(
                    tmdbApi: context.read<TmdbMovieService>(),
                  ),
                ),
                ChangeNotifierProvider<MovieListViewModel>(
                  create: (context) => MovieListViewModel(
                    context.read<TmdbMovieService>(),
                    context.read<PagedMoviesViewModel>(),
                  )..loadInitial(),
                ),
              ],
              child: const MovieListScreen(),
            ),
          ),
          GoRoute(
            path: '/my',
            builder: (context, state) => const MyPageScreen(),
            routes: [
              GoRoute(
                path: 'profile/edit', // 최종 경로: /my/profile/edit
                parentNavigatorKey: rootNavigatorKey, // 하단 NavigationBar를 가립니다.
                builder: (context, state) {
                  final auth = context.watch<AuthViewModel>();
                  if (auth.member == null) {
                    return Scaffold(
                      appBar: CommonAppBar(
                        title: '프로필 수정',
                        centerTitle: true,
                        onBack: () => context.pop(),
                      ),
                      body: Center(
                        child: auth.memberStatus == MemberLoadStatus.error
                            ? MovieLogButton(
                                label: '다시 시도',
                                width: 160,
                                onPressed: () => auth.loadMember(force: true),
                              )
                            : const CircularProgressIndicator(),
                      ),
                    );
                  }
                  return ChangeNotifierProvider<EditProfileViewModel>(
                    create: (context) => EditProfileViewModel(
                      context.read<MemberApiService>(),
                      context.read<AuthViewModel>(),
                    ),
                    child: const EditProfileScreen(),
                  );
                },
              ),
              // 10주차: 앱 정보(TMDB 출처). root Navigator에 띄워 하단 NavigationBar를 가립니다.
              GoRoute(
                path: 'about', // 최종 경로: /my/about
                parentNavigatorKey: rootNavigatorKey,
                builder: (context, state) =>
                    ChangeNotifierProvider<AboutViewModel>(
                  create: (_) => AboutViewModel(AppInfoService())..load(),
                  child: const AboutScreen(),
                ),
              ),
              GoRoute(
                path: 'favorites', // 최종 경로: /my/favorites
                parentNavigatorKey: rootNavigatorKey, // 하단 NavigationBar를 가립니다.
                builder: (context, state) => _MemberGate(
                  title: '내 즐겨찾기',
                  // 즐겨찾기 API에는 memberId를 보내지 않고 JWT로 사용자를 구분합니다.
                  // email은 화면 쪽 세션 구분(ValueKey)에만 사용합니다.
                  builder: (context, member, guard) =>
                      ChangeNotifierProvider<FavoritesViewModel>(
                    key: ValueKey('${member.email}:${guard.generation}'),
                    create: (context) => FavoritesViewModel(
                      favoriteApi: context.read<FavoriteApiService>(),
                      tmdbApi: context.read<TmdbMovieService>(),
                      sessionGuard: guard,
                      accountId: member.email,
                      onSessionExpired:
                          context.read<AuthViewModel>().expireSession,
                    ),
                    child: FavoritesScreen(
                      onOpenMovie: (movie) async {
                        await context.push('/movies/${movie.id}', extra: movie);
                      },
                    ),
                  ),
                ),
              ),
              GoRoute(
                path: 'ratings', // 최종 경로: /my/ratings
                // root Navigator 위에 표시해 하단 NavigationBar를 가립니다.
                parentNavigatorKey: rootNavigatorKey,
                // 8주차: memberId 대신 로그인 세션(토큰)으로 수정·삭제합니다.
                builder: (context, state) =>
                    ChangeNotifierProvider<MyRatingsViewModel>(
                  create: (context) => MyRatingsViewModel(
                    context.read<RatingApiService>(),
                    context.read<SessionRatings>(),
                    context.read<AuthViewModel>(),
                  ),
                  child: const MyRatingsScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  static int indexFromLocation(String path) {
    if (path.startsWith('/movies')) return 1;
    if (path.startsWith('/my')) return 2;
    return 0;
  }
}

/// 화면을 그릴 수 없는 경우(잘못된 id, 가입 전 등) 안내만 보여주는 화면
class _MessageScaffold extends StatelessWidget {
  const _MessageScaffold({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: title,
        centerTitle: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/home'),
      ),
      body: Center(child: Text(message)),
    );
  }
}

/// 내 정보(GET me)가 준비되고 SessionGuard의 현재 계정과 일치할 때만 [builder]를 그립니다.
/// 내 정보 조회가 실패하면 로딩만 계속 보여 주지 않고 재시도 버튼을 보여 줍니다.
class _MemberGate extends StatelessWidget {
  const _MemberGate({required this.title, required this.builder});

  final String title;
  final Widget Function(
    BuildContext context,
    MemberInfo member,
    SessionGuard guard,
  ) builder;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final member = auth.member;
    final guard = context.read<SessionGuard>();

    if (member == null && auth.memberStatus == MemberLoadStatus.error) {
      return Scaffold(
        appBar: CommonAppBar(
          title: title,
          centerTitle: true,
          onBack: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        body: Center(
          child: MovieLogButton(
            label: '내 정보 다시 조회',
            width: 180,
            onPressed: () => auth.loadMember(force: true),
          ),
        ),
      );
    }
    if (member == null) {
      // 상세를 바로 열어도 내 정보를 불러오도록 요청합니다. (이미 진행 중이면 무시됨)
      WidgetsBinding.instance.addPostFrameCallback((_) => auth.loadMember());
    }
    if (member == null || guard.accountId != member.email) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return builder(context, member, guard);
  }
}
