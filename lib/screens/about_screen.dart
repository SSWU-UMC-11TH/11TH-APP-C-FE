import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/about_view_model.dart';
import '../widgets/common_app_bar.dart';

/// 앱 정보(/my/about): 앱 이름·버전과 TMDB 출처를 보여 줍니다.
/// TMDB가 MovieLog를 보증하는 것처럼 보이지 않도록, 공식 문구를 그대로 쓰고
/// TMDB 로고는 MovieLog 로고보다 작게, 색·비율을 바꾸지 않고 표시합니다.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const routePath = '/my/about';

  @override
  Widget build(BuildContext context) {
    final versionLabel = context.watch<AboutViewModel>().versionLabel;

    return Scaffold(
      // 자식 페이지: 가운데 제목 + 왼쪽 뒤로가기
      appBar: CommonAppBar(
        title: '앱 정보',
        centerTitle: true,
        onBack: () => context.pop(),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 32),
          Center(
            child: Image.asset('assets/logos/movielog_logo.png', width: 84),
          ),
          const SizedBox(height: 24),
          const Text(
            'MovieLog',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            '버전 $versionLabel',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '영화 정보 · TMDB',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                // MovieLog 로고(84)보다 작게 표시합니다. 색·비율은 바꾸지 않습니다.
                Image.asset(
                  'assets/logos/tmdb_logo.png',
                  width: 72,
                  semanticLabel: 'TMDB 로고',
                  // 로고 파일이 빠져 있어도 화면 전체가 깨지지 않게 합니다.
                  errorBuilder: (context, error, stackTrace) =>
                      const Text('TMDB', style: AppTextStyles.titleMedium),
                ),
                const SizedBox(height: 16),
                const Text(
                  'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                  style: AppTextStyles.bodyMedium,
                ),
                const SizedBox(height: 8),
                const SelectableText(
                  'https://www.themoviedb.org',
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text('오픈소스 라이선스', style: AppTextStyles.titleMedium),
          const SizedBox(height: 12),
          const Text('Manrope · Material Symbols', style: AppTextStyles.bodyMedium),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'MovieLog',
                applicationVersion: versionLabel,
              ),
              child: const Text('Flutter/패키지 라이선스 보기'),
            ),
          ),
        ],
      ),
    );
  }
}
