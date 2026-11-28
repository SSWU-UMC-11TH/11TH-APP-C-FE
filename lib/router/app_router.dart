import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/service/favorite_api_service.dart';
import 'package:movielog/data/service/member_api_service.dart';
import 'package:movielog/data/service/rating_api_service.dart';
import 'package:movielog/data/service/sign_up_service.dart';
import 'package:movielog/data/service/tmdb_movie_service.dart';
import 'package:movielog/screens/editProfileScreen.dart';
import 'package:movielog/screens/favoritesScreen.dart';
import 'package:movielog/screens/homeScreen.dart';
import 'package:movielog/screens/loginScreen.dart';
import 'package:movielog/screens/movieDetailScreen.dart';
import 'package:movielog/screens/movieListScreen.dart';
import 'package:movielog/screens/movieSearchScreen.dart';
import 'package:movielog/screens/myRatingsScreen.dart';
import 'package:movielog/screens/profileScreen.dart';
import 'package:movielog/screens/signupScreen.dart';
import 'package:movielog/screens/splashScreen.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/edit_profile_view_model.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/movie_detail_view_model.dart';
import 'package:movielog/view_models/movie_home_view_model.dart';
import 'package:movielog/view_models/my_ratings_view_model.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/view_models/sign_up_view_model.dart';
import 'package:movielog/widgets/main_shell.dart';
import 'package:movielog/widgets/movielog_button.dart';
import 'package:provider/provider.dart';

String? authRedirect(AuthStatus status, String location) {
  const publicPaths = {'/login', '/register'};
  final atStart = location == '/start';
  final atPublic = publicPaths.contains(location);

  return switch (status) {
    AuthStatus.initializing ||
    AuthStatus.retryRequired =>
      atStart ? null : '/start',
    AuthStatus.signedOut ||
    AuthStatus.authenticating =>
      atPublic ? null : '/login',
    AuthStatus.signedIn => (atStart || atPublic) ? '/home' : null,
  };
}

/// 내 정보가 준비되고 현재 세션과 일치할 때까지 보여줄 화면
Widget _sessionPending(AuthViewModel auth, String title) {
  return Scaffold(
    appBar: AppBar(title: Text(title), centerTitle: true),
    body: Center(
      child: auth.member == null && auth.memberStatus == MemberLoadStatus.error
          ? MovieLogButton(
              label: '내 정보 다시 조회',
              onPressed: () => auth.loadMember(force: true),
            )
          : const CircularProgressIndicator(),
    ),
  );
}

class AppRouter {
  AppRouter._();

  static final rootNavigatorKey = GlobalKey<NavigatorState>();

  static GoRouter createRouter(AuthViewModel authViewModel) {
    return GoRouter(
      initialLocation: '/start',
      navigatorKey: rootNavigatorKey,
      refreshListenable: authViewModel,
      redirect: (context, state) =>
          authRedirect(authViewModel.status, state.uri.path),
      routes: [
        GoRoute(
          path: '/start',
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
        GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
        GoRoute(
          path: '/register',
          builder: (c, s) => ChangeNotifierProvider<SignUpViewModel>(
            create: (context) =>
                SignUpViewModel(context.read<SignUpService>()),
            child: const SignUpScreen(),
          ),
        ),

        // 검색: 정적 경로를 동적 :movieId보다 먼저 등록해야 'search'가 영화 ID로 해석되지 않음
        GoRoute(
          path: '/movies/search',
          builder: (c, s) => ChangeNotifierProvider<PagedMoviesViewModel>(
            create: (context) =>
                PagedMoviesViewModel(tmdbApi: context.read<TmdbMovieService>()),
            child: MovieSearchScreen(
              onOpenMovie: (movie) async {
                await c.push('/movies/${movie.id}', extra: movie);
              },
            ),
          ),
        ),

        // 상세 (탭 바 바깥)
        GoRoute(
          path: '/movies/:movieId',
          builder: (c, s) {
            final movieId =
                int.tryParse(s.pathParameters['movieId'] ?? '') ?? 0;
            final movie =
                s.extra is TmdbMovieDto ? s.extra as TmdbMovieDto : null;
            final auth = c.watch<AuthViewModel>();
            final guard = c.read<SessionGuard>();
            final member = auth.member;

            if (member == null || guard.accountId != member.email) {
              return _sessionPending(auth, '영화 상세');
            }

            // 계정/세션이 바뀌면 key가 바뀌어 이전 계정의 ViewModel을 버립니다.
            return MultiProvider(
              key: ValueKey('${member.email}:${guard.generation}'),
              providers: [
                ChangeNotifierProvider<MovieDetailViewModel>(
                  create: (context) => MovieDetailViewModel(
                    context.read<RatingApiService>(),
                    context.read<AuthViewModel>(),
                    context.read<MyRatingsViewModel>(),
                    movieId,
                  ),
                ),
                ChangeNotifierProvider<FavoriteDetailViewModel>(
                  create: (context) => FavoriteDetailViewModel(
                    movieId: movieId,
                    favoriteApi: context.read<FavoriteApiService>(),
                    sessionGuard: guard,
                    accountId: member.email,
                    onSessionExpired:
                        context.read<AuthViewModel>().expireSession,
                  ),
                ),
              ],
              child: MovieDetailScreen(movieId: movieId, movie: movie),
            );
          },
        ),

        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              MainShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/home',
                builder: (c, s) => ChangeNotifierProvider<MovieHomeViewModel>(
                  create: (context) =>
                      MovieHomeViewModel(context.read<TmdbMovieService>())
                        ..loadPopular(),
                  child: const HomeScreen(),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/movies',
                builder: (c, s) => ChangeNotifierProvider<PagedMoviesViewModel>(
                  create: (context) => PagedMoviesViewModel(
                      tmdbApi: context.read<TmdbMovieService>())
                    ..loadInitial()
                    ..loadGenres(),
                  child: const MovieListScreen(),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/my',
                builder: (c, s) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'ratings',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (c, s) => const MyRatingsScreen(),
                  ),
                  GoRoute(
                    path: 'favorites', // /my/favorites
                    parentNavigatorKey: rootNavigatorKey, // 하단 탭을 가림
                    builder: (context, state) {
                      final auth = context.watch<AuthViewModel>();
                      final guard = context.read<SessionGuard>();
                      final member = auth.member;

                      if (member == null || guard.accountId != member.email) {
                        return _sessionPending(auth, '내 즐겨찾기');
                      }

                      return ChangeNotifierProvider<FavoritesViewModel>(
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
                            await context.push('/movies/${movie.id}',
                                extra: movie);
                          },
                        ),
                      );
                    },
                  ),
                  GoRoute(
                    path: 'profile/edit',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) {
                      final auth = context.watch<AuthViewModel>();
                      if (auth.member == null) {
                        return _sessionPending(auth, '프로필 수정');
                      }
                      return ChangeNotifierProvider<EditProfileViewModel>(
                        create: (context) => EditProfileViewModel(
                            context.read<MemberApiService>(), auth),
                        child: const EditProfileScreen(),
                      );
                    },
                  ),
                ],
              ),
            ]),
          ],
        ),
      ],
    );
  }
}
