import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/view_models/auth_view_model.dart';

void main() {
  group('authRedirect - 보호 화면 접근 제어 (Smoke Test 9단계)', () {
    test('로그아웃 상태에서 보호 화면(/my/about)에 가면 /login으로 보냅니다', () {
      expect(authRedirect(AuthStatus.signedOut, '/my/about'), '/login');
      expect(authRedirect(AuthStatus.signedOut, '/home'), '/login');
    });

    test('로그아웃 상태에서도 로그인·회원가입 화면은 그대로 둡니다', () {
      expect(authRedirect(AuthStatus.signedOut, '/login'), isNull);
      expect(authRedirect(AuthStatus.signedOut, '/register'), isNull);
    });

    test('토큰 확인 중에는 Splash(/start)에 머뭅니다', () {
      expect(authRedirect(AuthStatus.initializing, '/home'), '/start');
      expect(authRedirect(AuthStatus.initializing, '/start'), isNull);
    });

    test('로그인 상태에서 로그인 화면에 가면 홈으로 보내고, 보호 화면은 허용합니다', () {
      expect(authRedirect(AuthStatus.signedIn, '/login'), '/home');
      expect(authRedirect(AuthStatus.signedIn, '/my/about'), isNull);
    });
  });

  group('SessionGuard - 로그아웃 뒤 늦게 온 응답 무시', () {
    test('invalidate 후에는 이전 세션 응답이 현재 세션으로 인정되지 않습니다', () {
      final guard = SessionGuard();
      final generation = guard.startSession('member-1');
      expect(guard.isCurrent(generation, 'member-1'), isTrue);

      guard.invalidate();
      expect(guard.isCurrent(generation, 'member-1'), isFalse);
    });
  });
}
