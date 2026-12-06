import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import 'movielog_button.dart';

/// [9주차] 영화 카드 목록 아래에 붙는 footer. (더 보기 · 추가 로딩 · 재시도 · 끝)
///
/// - 다음 page가 있으면: "더 보기" 버튼
/// - 요청 중: 기존 카드는 그대로 두고 버튼에 로딩 표시(비활성)
/// - 실패: 오류 문구 + "다음 페이지 다시 시도" (같은 page를 다시 요청한다)
/// - 마지막 page: 더 보기를 숨기고 끝 안내
///
/// [Challenge] 무한 스크롤 화면은 [showLoadMoreButton]을 false로 넘긴다.
/// 스크롤이 다음 page를 부르므로 "더 보기" 버튼 대신 하단 로딩만 보여 주고,
/// 실패했을 때의 재시도 버튼은 그대로 둔다.
class MoviePageFooter extends StatelessWidget {
  const MoviePageFooter({
    super.key,
    required this.vm,
    this.showLoadMoreButton = true,
  });

  final PagedMoviesViewModel vm;
  final bool showLoadMoreButton;

  @override
  Widget build(BuildContext context) {
    if (!vm.hasMore && !vm.isLoadingMore && vm.loadMoreError == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          '더 이상 조회할 페이지가 없습니다.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textSub),
        ),
      );
    }

    // [Challenge] 무한 스크롤: 오류가 없으면 버튼 없이 하단 로딩만 보여 준다.
    if (!showLoadMoreButton && vm.loadMoreError == null) {
      return SizedBox(
        height: 72,
        child: Center(
          child: vm.isLoadingMore
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.primary,
                  ),
                )
              : null,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (vm.loadMoreError != null) ...[
            Text(
              vm.loadMoreError!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
          ],
          MovieLogButton(
            width: double.infinity,
            label: vm.loadMoreError == null ? '더 보기' : '다음 페이지 다시 시도',
            isLoading: vm.isLoadingMore,
            onPressed: vm.phase == LoadPhase.ready ? vm.loadNextPage : null,
          ),
        ],
      ),
    );
  }
}
