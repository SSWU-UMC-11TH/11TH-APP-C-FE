/// POST /v8/auth/login 요청 body
class LoginRequest {
  const LoginRequest({required this.email, required this.password});

  final String email;
  final String password;

  Map<String, dynamic> toJson() => {
        'email': email.trim(),
        // 비밀번호는 trim하지 않고, 어디에도 저장하거나 출력하지 않습니다.
        'password': password,
      };
}

/// 로그인 성공 result. v7 명세에는 memberId가 없으므로 만들어내지 않습니다.
class LoginResult {
  const LoginResult({required this.nickname, required this.accessToken});

  final String nickname;
  final String accessToken;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      nickname: json['nickname'] as String,
      accessToken: json['accessToken'] as String,
    );
  }
}
