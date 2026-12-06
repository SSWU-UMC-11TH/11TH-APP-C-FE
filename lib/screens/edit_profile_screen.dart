import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/auth_view_model.dart';
import '../view_models/edit_profile_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/movielog_button.dart';

/// 프로필 수정: 이메일은 읽기 전용, 닉네임만 PATCH /v8/members/me로 수정합니다.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final member = context.read<AuthViewModel>().member;
    _controller = TextEditingController(text: member?.nickname ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final viewModel = context.read<EditProfileViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    final success = await viewModel.save(_controller.text);
    if (!mounted) return;

    if (success) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('프로필을 수정했어요.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      // 마이페이지로 돌아가면 새 닉네임이 이미 반영되어 있습니다.
      router.pop();
    } else if (viewModel.message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(viewModel.message!),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
    // 세션 만료면 save()가 false를 반환하고 Router가 /login으로 보냅니다. (pop 하지 않음)
  }

  @override
  Widget build(BuildContext context) {
    final email = context.select<AuthViewModel, String?>((a) => a.member?.email);

    return Consumer<EditProfileViewModel>(
      builder: (context, viewModel, child) {
        final saving = viewModel.status == EditProfileStatus.saving;
        return PopScope(
          canPop: !saving, // 저장 중에는 화면을 벗어나지 않습니다.
          child: Scaffold(
            appBar: CommonAppBar(
              title: '프로필 수정',
              centerTitle: true,
              onBack: saving ? null : () => context.pop(),
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('이메일', style: AppTextStyles.titleMedium),
                    const SizedBox(height: 8),
                    TextFormField(
                      initialValue: email,
                      enabled: false, // 이메일은 읽기 전용입니다.
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.mail_outline),
                        filled: true,
                        fillColor: AppColors.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text('닉네임', style: AppTextStyles.titleMedium),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _controller,
                      enabled: !saving,
                      maxLength: 12,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => viewModel.onNicknameChanged(),
                      onSubmitted: (_) => saving ? null : _submit(),
                      decoration: InputDecoration(
                        hintText: '2~12자',
                        prefixIcon: const Icon(Icons.person_outline),
                        // 길이·중복(MEMBER409_1)·COMMON400은 입력칸 아래에 표시합니다.
                        errorText: viewModel.nicknameError,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const Spacer(),
                    MovieLogButton(
                      label: '저장',
                      width: double.infinity,
                      isLoading: saving,
                      onPressed: saving ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
