import 'package:flutter/foundation.dart';

/// 화면이 사라진(dispose) 뒤 늦게 도착한 응답이 notifyListeners()를 호출하지 않게 막습니다.
/// notifyListeners() 대신 notifyIfAlive(), 결과 반영 전에는 isDisposed를 확인합니다.
mixin SafeNotify on ChangeNotifier {
  bool _disposed = false;
  bool get isDisposed => _disposed;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void notifyIfAlive() {
    if (!_disposed) notifyListeners();
  }
}
