import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../view_models/about_view_model.dart';

/// [10주차] 앱 정보 화면. (마이페이지 ⓘ → /my/about)
///
/// 앱 이름, package_info_plus로 읽은 버전, TMDB 출처를 보여 준다.
/// 글자 스타일은 TextStyle을 직접 만들지 않고 AppTextStyles를 사용한다.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const routePath = '/my/about';

  @override
  Widget build(BuildContext context) {
    final versionLabel = context.watch<AboutViewModel>().versionLabel;

    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          '앱 정보',
          style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 48),
          Center(
            child: Image.asset('assets/logos/movielog_logo.png', width: 84),
          ),
          const SizedBox(height: 32),
          const Text(
            'MovieLog',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            '버전 $versionLabel',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 36),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.gray),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '영화 정보 · TMDB',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.violet,
                  ),
                ),
                const SizedBox(height: 12),
                // 공식 TMDB 로고. 색상·비율·방향을 바꾸지 않고, 가로로 긴 로고라
                // width 120이어도 MovieLog 로고(84 × 84)보다 크게 보이지 않는다.
                Image.asset('assets/logos/tmdb_logo.png', width: 120),
                const SizedBox(height: 16),
                const Text(
                  'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                  style: AppTextStyles.bodyMedium,
                ),
                const SizedBox(height: 10),
                const SelectableText(
                  'https://www.themoviedb.org',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text('오픈소스 라이선스', style: AppTextStyles.titleMedium),
          const SizedBox(height: 16),
          const Text(
            'Manrope · Material Symbols',
            style: AppTextStyles.bodyMedium,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: EdgeInsets.zero,
              ),
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'MovieLog',
              ),
              child: const Text('Flutter/패키지 라이선스 보기'),
            ),
          ),
        ],
      ),
    );
  }
}
