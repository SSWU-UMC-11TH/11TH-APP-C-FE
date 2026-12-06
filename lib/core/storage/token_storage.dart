import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 액세스 토큰 저장·조회·삭제 규칙을 한곳에 모은 추상화.
/// 인증 흐름(AuthViewModel·Interceptor)은 구체적인 저장소 구현을 모릅니다.
abstract interface class TokenStorage {
  Future<void> saveAccessToken(String token);
  Future<String?> readAccessToken();
  Future<void> deleteAccessToken();
}

/// iOS Keychain / Android Keystore로 암호화해 저장하는 구현.
/// 토큰은 SharedPreferences(평문)에 저장하지 않습니다. 비밀번호는 어디에도 저장하지 않습니다.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage(this._storage);

  static const _accessTokenKey = 'movielog.access_token';
  final FlutterSecureStorage _storage;

  @override
  Future<void> saveAccessToken(String token) {
    return _storage.write(key: _accessTokenKey, value: token);
  }

  @override
  Future<String?> readAccessToken() {
    return _storage.read(key: _accessTokenKey);
  }

  @override
  Future<void> deleteAccessToken() {
    return _storage.delete(key: _accessTokenKey);
  }
}
