import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/network/movie_log_client.dart';
import '../core/network/tmdb_client.dart';
import '../core/session/auth_session_bridge.dart';
import '../core/session/session_guard.dart';
import '../core/storage/token_storage.dart';
import '../data/services/auth_api_service.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/member_api_service.dart';
import '../data/services/rating_api_service.dart';
import '../data/services/sign_up_service.dart';
import '../data/services/tmdb_movie_service.dart';
import '../router/app_router.dart';
import '../theme/app_theme.dart';
import '../view_models/auth_view_model.dart';
import '../view_models/session_ratings.dart';

class MovieLogApp extends StatefulWidget {
  const MovieLogApp({super.key});

  @override
  State<MovieLogApp> createState() => _MovieLogAppState();
}

class _MovieLogAppState extends State<MovieLogApp> {
  // Client·저장소는 앱이 살아있는 동안 한 번만 만듭니다.
  final TokenStorage _tokenStorage =
      SecureTokenStorage(const FlutterSecureStorage());

  // 공개용: 로그인·회원가입·중복 체크·유저별 평점 조회 (AuthInterceptor 없음)
  late final _publicClient = createMovieLogClient();

  // 보호용: 내 정보·평점 등록/수정/삭제 (AuthInterceptor가 MovieLog JWT를 붙임)
  late final _authClient = createAuthMovieLogClient(_tokenStorage);

  @override
  Widget build(BuildContext context) {
    // TMDB Client에는 MovieLog JWT Interceptor를 붙이지 않습니다. (TMDB Token만 사용)
    return MultiProvider(
      providers: [
        Provider<TokenStorage>.value(value: _tokenStorage),
        Provider<TmdbMovieService>(
          create: (_) => TmdbMovieService(createTmdbClient()),
        ),
        // 공개 Client
        Provider<AuthApiService>(
          create: (_) => AuthApiService(_publicClient),
        ),
        Provider<SignUpService>(
          create: (_) => SignUpService(_publicClient),
        ),
        // 보호 Client (RatingApiService는 공개 조회용 Client도 함께 받음)
        Provider<MemberApiService>(
          create: (_) => MemberApiService(_authClient),
        ),
        Provider<RatingApiService>(
          create: (_) => RatingApiService(_publicClient, _authClient),
        ),
        // 9주차: 즐겨찾기(/v8/favorites)도 보호 Client를 사용합니다. (새 Dio를 만들지 않음)
        Provider<FavoriteApiService>(
          create: (_) => FavoriteApiService(_authClient),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          create: (context) => AuthViewModel(
            context.read<AuthApiService>(),
            context.read<MemberApiService>(),
            context.read<TokenStorage>(),
          ),
        ),
        // 9주차: AuthViewModel의 세션 변화(sessionVersion·내 정보 email)를 SessionGuard에 전달합니다.
        // lazy: false → 앱 시작부터 세션 변화를 놓치지 않고 따라갑니다.
        Provider<AuthSessionBridge>(
          lazy: false,
          create: (context) {
            final auth = context.read<AuthViewModel>();
            return AuthSessionBridge(
              authSignals: auth,
              sessionVersion: () => auth.sessionVersion,
              verifiedEmail: () => auth.status == AuthStatus.signedIn
                  ? auth.member?.email
                  : null,
            );
          },
          dispose: (_, bridge) => bridge.dispose(),
        ),
        Provider<SessionGuard>(
          create: (context) => context.read<AuthSessionBridge>().guard,
        ),
        // 이번 로그인 세션에서 등록한 평점 (메모리 전용)
        ChangeNotifierProvider<SessionRatings>(
          create: (_) => SessionRatings(),
        ),
      ],
      child: const _MovieLogRouterApp(),
    );
  }
}

/// GoRouter를 initState에서 한 번만 만들기 위한 호스트.
/// build()에서 만들면 다시 그려질 때마다 Router가 새로 생겨 위치가 초기화됩니다.
class _MovieLogRouterApp extends StatefulWidget {
  const _MovieLogRouterApp();

  @override
  State<_MovieLogRouterApp> createState() => _MovieLogRouterAppState();
}

class _MovieLogRouterAppState extends State<_MovieLogRouterApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final authViewModel = context.read<AuthViewModel>();
    _router = AppRouter.createRouter(authViewModel);
    // 첫 build 이후 세션 복원(토큰 읽기 → GET me)을 시작합니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) authViewModel.restoreSession();
    });
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'MovieLog',
      theme: AppTheme.light,
      routerConfig: _router,
    );
  }
}
