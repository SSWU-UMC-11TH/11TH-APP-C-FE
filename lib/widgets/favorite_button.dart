import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/favorite_detail_view_model.dart';

/// 영화 상세 제목 오른쪽의 북마크(즐겨찾기) 버튼.
/// 조회·등록·해제 중에는 이 자리에만 로딩을 보여 주고, 결과는 Snackbar로 안내합니다.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  Future<void> _toggle(BuildContext context, FavoriteDetailViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    await vm.toggle();
    if (!context.mounted) return;
    final message = vm.errorMessage ??
        (vm.isFavorite ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoriteDetailViewModel>(
      builder: (context, vm, _) {
        final busy = vm.isLoading || vm.isSaving;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 56,
              height: 48,
              child: busy
                  ? const Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  // 첫 여부 조회에 실패하면 북마크 자리에 "다시 확인" 버튼을 보여 줍니다.
                  : !vm.hasLoadedStatus
                      ? IconButton(
                          tooltip: '즐겨찾기 여부 다시 확인',
                          color: AppColors.primary,
                          onPressed: vm.load,
                          icon: const Icon(Icons.refresh),
                        )
                      : IconButton(
                          tooltip: vm.isFavorite ? '즐겨찾기 해제' : '즐겨찾기 추가',
                          color: AppColors.primary,
                          onPressed: () => _toggle(context, vm),
                          icon: Icon(
                            vm.isFavorite
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                          ),
                        ),
            ),
            const Text('즐겨찾기', style: AppTextStyles.bodySmall),
          ],
        );
      },
    );
  }
}
