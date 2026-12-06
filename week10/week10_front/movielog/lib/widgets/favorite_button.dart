import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../view_models/favorite_detail_view_model.dart';

/// [9주차] 영화 상세의 제목·정보 텍스트 오른쪽에 두는 북마크 버튼.
///
/// 3주차의 화면 내부 mock 상태 대신 FavoriteDetailViewModel(서버 값)을 구독한다.
/// - 첫 여부 조회 중·등록/해제 중: 북마크 자리에만 CircularProgressIndicator
/// - 서버 성공을 확인한 뒤에만 아이콘이 바뀐다. 실패하면 이전 아이콘 그대로다.
/// - 결과는 3주차처럼 Snackbar로 안내한다.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  /// 문구는 서버 요청 결과를 따른다.
  Future<void> _toggle(
    BuildContext context,
    FavoriteDetailViewModel vm,
  ) async {
    final before = vm.isFavorite;
    await vm.toggle();
    if (!context.mounted) return;
    // 오류도 없고 상태도 그대로면 반영된 결과가 없는 것이다. (세션이 바뀌어 버려진 응답 등)
    if (vm.errorMessage == null && vm.isFavorite == before) return;
    final message = vm.errorMessage ??
        (vm.isFavorite ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoriteDetailViewModel>(
      builder: (context, vm, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 62,
              height: 48,
              child: vm.isLoading || vm.isSaving
                  ? const Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : IconButton(
                      tooltip: vm.isFavorite ? '즐겨찾기 해제' : '즐겨찾기 등록',
                      iconSize: 28,
                      color: AppColors.primary,
                      // 여부를 확인하지 못했으면 누를 수 없다.
                      onPressed: vm.hasLoadedStatus
                          ? () => _toggle(context, vm)
                          : null,
                      icon: Icon(
                        vm.isFavorite ? Icons.bookmark : Icons.bookmark_border,
                      ),
                    ),
            ),
            const Text(
              '즐겨찾기',
              style: TextStyle(fontSize: 11, color: AppColors.textSub),
            ),
            // 첫 여부 조회에 실패했을 때만 북마크와 같은 너비의 새로고침 버튼을 보여 준다.
            if (!vm.hasLoadedStatus && !vm.isLoading)
              SizedBox(
                width: 62,
                child: IconButton(
                  tooltip: '여부 다시 확인',
                  color: AppColors.primary,
                  onPressed: vm.load,
                  icon: const Icon(Icons.refresh),
                ),
              ),
          ],
        );
      },
    );
  }
}
