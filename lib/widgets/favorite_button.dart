import 'package:flutter/material.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';
import 'package:provider/provider.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  Future<void> _toggle(BuildContext context, FavoriteDetailViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await vm.toggle();
    if (message == null) return; // 만료·화면 이탈이면 안내하지 않음
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Consumer<FavoriteDetailViewModel>(
      builder: (context, vm, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 62,
              height: 56,
              child: vm.isLoading || vm.isSaving
                  ? Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: primary),
                      ),
                    )
                  : IconButton(
                      color: primary,
                      onPressed: vm.hasLoadedStatus
                          ? () => _toggle(context, vm)
                          : null,
                      icon: Icon(vm.isFavorite
                          ? Icons.bookmark
                          : Icons.bookmark_border),
                    ),
            ),
            const Text('즐겨찾기', style: TextStyle(fontSize: 12)),
            // 첫 여부 조회에 실패했을 때만 다시 확인 버튼 표시
            if (!vm.hasLoadedStatus && !vm.isLoading)
              IconButton(
                tooltip: '여부 다시 확인',
                color: primary,
                onPressed: vm.load,
                icon: const Icon(Icons.refresh),
              ),
          ],
        );
      },
    );
  }
}
