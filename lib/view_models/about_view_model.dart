import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/services/app_info_service.dart';

/// 앱 정보 화면 상태: 버전 문구만 관리합니다.
/// 버전은 화면에 직접 적지 않고 package_info_plus로 읽어 오므로,
/// pubspec.yaml의 version을 바꾸고 다시 빌드하면 화면 값도 바뀝니다.
class AboutViewModel extends ChangeNotifier with SafeNotify {
  AboutViewModel(this._service);

  final AppInfoService _service;

  String _versionLabel = '확인 중...';
  String get versionLabel => _versionLabel;

  Future<void> load() async {
    try {
      _versionLabel = await _service.getVersionLabel();
    } catch (_) {
      // 읽기에 실패해도 화면 전체를 오류로 만들지 않고 문구만 바꿉니다.
      _versionLabel = '확인할 수 없음';
    }
    // 버전을 읽는 동안 화면을 벗어났으면 알리지 않습니다. (SafeNotify)
    notifyIfAlive();
  }
}
