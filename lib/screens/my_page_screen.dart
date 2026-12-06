import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/member_info.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/common_app_bar.dart';
import 'about_screen.dart';

/// 통계 한 칸에 들어갈 데이터.
class ProfileStat {
  const ProfileStat({required this.label, required this.value});

  final String label;
  final String value;
}

const _profileStats = [
  ProfileStat(label: '본 영화', value: '342'),
  ProfileStat(label: '평점', value: '4.2'),
  ProfileStat(label: '즐겨찾기', value: '58'),
];

const _favoriteGenres = ['드라마', 'SF', '애니메이션'];

class MyPageScreen extends StatelessWidget {
  const MyPageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '내 프로필',
        actions: [
          // 10주차: 앱 정보 진입점. 로그아웃 버튼 왼쪽에 둡니다.
          IconButton(
            onPressed: () => context.push(AboutScreen.routePath),
            icon: const Icon(Icons.info_outline),
            color: AppColors.primary,
            tooltip: '앱 정보',
          ),
          // 토큰과 member를 지우면 Router가 /login으로 보냅니다. (만료 Snackbar 없음)
          IconButton(
            onPressed: () => context.read<AuthViewModel>().logout(),
            icon: const Icon(Icons.logout),
            color: AppColors.primary,
            tooltip: '로그아웃',
          ),
        ],
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileHeader(
              imageAsset: 'assets/images/profile/profile_movielog.jpg',
            ),
            SizedBox(height: 32),
            ProfileStats(stats: _profileStats),
            SizedBox(height: 32),
            FavoriteGenres(genres: _favoriteGenres),
            SizedBox(height: 24),
            MyRatingsEntryTile(),
            SizedBox(height: 12),
            // 9주차: "내가 등록한 평점" 아래에 "내 즐겨찾기" 행
            MyFavoritesEntryTile(),
            SizedBox(height: 24),
            EditProfileButton(),
          ],
        ),
      ),
    );
  }
}

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, this.imageAsset});

  /// 프로필 이미지가 없으면 null을 넘겨 기본 아이콘을 표시합니다.
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primaryContainer,
          ),
          child: ClipOval(
            child: imageAsset == null
                ? const _DefaultProfileIcon()
                : Image.asset(
                    imageAsset!,
                    width: 144,
                    height: 144,
                    fit: BoxFit.cover,
                    // 파일을 못 읽으면 기본 아이콘으로 대체합니다.
                    errorBuilder: (context, error, stackTrace) =>
                        const _DefaultProfileIcon(),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        // GET /v8/members/me 결과(닉네임·이메일)를 구독합니다. (수정하면 바로 반영)
        const _MemberInfoText(),
      ],
    );
  }
}

/// 내 정보 표시: 불러오는 중 / 실패(재시도) / 닉네임·이메일
class _MemberInfoText extends StatelessWidget {
  const _MemberInfoText();

  @override
  Widget build(BuildContext context) {
    final member = context.select<AuthViewModel, MemberInfo?>((a) => a.member);
    final loadStatus =
        context.select<AuthViewModel, MemberLoadStatus>((a) => a.memberStatus);

    if (member == null) {
      if (loadStatus == MemberLoadStatus.error) {
        return Column(
          children: [
            Text(
              '내 정보를 불러오지 못했어요.',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.gray),
            ),
            TextButton(
              onPressed: () =>
                  context.read<AuthViewModel>().loadMember(force: true),
              child: const Text('다시 시도'),
            ),
          ],
        );
      }
      return const Padding(
        padding: EdgeInsets.all(8),
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                member.nickname,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.titleLarge,
              ),
            ),
            const SizedBox(width: 6),
            SvgPicture.asset(
              'assets/icons/movie.svg',
              width: 22,
              height: 22,
              colorFilter: const ColorFilter.mode(
                AppColors.primary,
                BlendMode.srcIn,
              ),
              semanticsLabel: '영화 아이콘',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          member.email,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.gray),
        ),
      ],
    );
  }
}

class _DefaultProfileIcon extends StatelessWidget {
  const _DefaultProfileIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 144,
      height: 144,
      color: AppColors.card,
      alignment: Alignment.center,
      child: const Icon(Icons.person, size: 72, color: AppColors.gray),
    );
  }
}

class ProfileStats extends StatelessWidget {
  const ProfileStats({super.key, required this.stats});

  final List<ProfileStat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: StatItem(label: stats[i].label, value: stats[i].value),
          ),
        ],
      ],
    );
  }
}

class StatItem extends StatelessWidget {
  const StatItem({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(label, style: AppTextStyles.bodySmall),
          const SizedBox(height: 8),
          Text(value, style: AppTextStyles.statValue),
        ],
      ),
    );
  }
}

class FavoriteGenres extends StatelessWidget {
  const FavoriteGenres({super.key, required this.genres});

  final List<String> genres;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('선호하는 장르', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: genres
              .map(
                (genre) => Chip(
                  label: Text(genre),
                  backgroundColor: AppColors.primaryContainer,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class EditProfileButton extends StatelessWidget {
  const EditProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    // 내 정보를 받은 뒤에만 켭니다. (수정 화면의 이메일·닉네임 초기값이 필요)
    final hasMember =
        context.select<AuthViewModel, bool>((a) => a.member != null);
    return ElevatedButton(
      onPressed: hasMember ? () => context.push('/my/profile/edit') : null,
      child: const Text('프로필 수정'),
    );
  }
}

/// 마이페이지 → "내가 등록한 평점" 자식 화면으로 들어가는 행
class MyRatingsEntryTile extends StatelessWidget {
  const MyRatingsEntryTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.star_outline, color: AppColors.primary),
        title: const Text('내가 등록한 평점', style: AppTextStyles.titleMedium),
        trailing: const Icon(Icons.chevron_right),
        // push: 마이페이지 위에 쌓여서 뒤로가면 마이페이지로 돌아옵니다.
        onTap: () => context.push('/my/ratings'),
      ),
    );
  }
}

class MyFavoritesEntryTile extends StatelessWidget {
  const MyFavoritesEntryTile({super.key});

  @override
  Widget build(BuildContext context) {
    // 내 정보(GET me)가 준비된 뒤에만 활성화합니다. (계정 구분에 email 사용)
    final hasMember =
        context.select<AuthViewModel, bool>((a) => a.member != null);
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        enabled: hasMember,
        leading: const Icon(Icons.bookmark_outline, color: AppColors.primary),
        title: const Text('내 즐겨찾기', style: AppTextStyles.titleMedium),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/my/favorites'),
      ),
    );
  }
}
