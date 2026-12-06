import 'package:flutter/foundation.dart';

import 'session_guard.dart';

/// AuthViewModel의 상태 변화를 SessionGuard에 전달만 합니다.
/// 인증 상태의 기준은 8주차 AuthViewModel이 그대로 가집니다.
class AuthSessionBridge {
  AuthSessionBridge({
    required this.authSignals,
    required this.sessionVersion,
    required this.verifiedEmail,
  }) {
    authSignals.addListener(_sync);
    _sync();
  }

  final Listenable authSignals;
  final int Function() sessionVersion;

  /// signedIn이고 내 정보(GET me)가 준비되기 전까지는 null입니다.
  final String? Function() verifiedEmail;
  final guard = SessionGuard();
  int? _seenVersion;
  String? _seenEmail;
  bool _disposed = false;

  void _sync() {
    if (_disposed) return;
    final version = sessionVersion();
    final email = verifiedEmail();
    // 닉네임 수정 등 다른 변화로는 세션을 다시 시작하지 않습니다.
    if (version == _seenVersion && email == _seenEmail) return;
    _seenVersion = version;
    _seenEmail = email;
    guard.invalidate();
    if (email != null) guard.startSession(email);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    authSignals.removeListener(_sync);
    guard.invalidate();
  }
}
