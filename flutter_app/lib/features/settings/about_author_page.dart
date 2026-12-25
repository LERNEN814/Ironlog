// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/ui/glass/glass_card.dart';
import '../../core/ui/motion/chromatic_bloom_text.dart';
import '../../core/ui/motion/entrance.dart';

/// Dedicated author & project manifesto page inspired by GymMane's about
/// layout, reachable from both HomePage top-left `IronLog` and Settings.
class AboutAuthorPage extends StatelessWidget {
  const AboutAuthorPage({super.key});

  static const String _repoUrl = 'https://github.com/LERNEN814/Ironlog';
  static const String _issuesUrl = 'https://github.com/LERNEN814/Ironlog/issues';

  Future<void> _copyLink(
    BuildContext context, {
    required String label,
    required String url,
  }) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('已复制$label：$url')));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('关于作者')),
      body: RiseScope(
        id: 'ironlog-about-author',
        once: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  riseAll([
                    GlassCard(
                      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
                      child: Column(
                        children: [
                          Container(
                            width: 104,
                            height: 104,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  colors.accent,
                                  const Color(0xFF38BDF8),
                                  const Color(0xFFA78BFA),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colors.accent.withValues(alpha: 0.28),
                                  blurRadius: 18,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/branding/author_avatar.jpg',
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: colors.cardSurface,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.person_rounded,
                                    size: 42,
                                    color: colors.accent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          ChromaticBloomText(
                            'LERNEN814',
                            style: AppTypography.pageTitle,
                            showShimmerBars: true,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'IronLog 独立开发者 · 力量训练爱好者',
                            style: AppTypography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colors.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              'IronLog v2.2.0 · 纯本地离线版',
                              style: AppTypography.tabularNumbers(
                                AppTypography.label.copyWith(
                                  color: colors.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    GlassCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('为什么做 IronLog', style: AppTypography.cardTitle),
                          const SizedBox(height: 8),
                          Text(
                            '为真正的铁馆训练打造一个顺手、零广告、无需登录且完全离线的力量训练记录工具：'
                            '保留轻量化分化模板的同时把自由度还给训练现场，支持组间歇蓝牙耳机媒体通道提醒、'
                            '单边/合并重量区分、统一矢量肌肉热力图以及多算法训练量感知 1RM 估算。',
                            style: AppTypography.body.copyWith(
                              color: colors.textSecondary,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    GlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.code_rounded),
                              title: const Text('GitHub 开源仓库'),
                              subtitle: const Text(_repoUrl),
                              trailing: const Icon(Icons.copy_rounded, size: 18),
                              onTap: () => _copyLink(
                                context,
                                label: '仓库地址',
                                url: _repoUrl,
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.bug_report_outlined),
                              title: const Text('问题反馈与建议'),
                              subtitle: const Text('复制 GitHub Issues 地址'),
                              trailing: const Icon(Icons.copy_rounded, size: 18),
                              onTap: () => _copyLink(
                                context,
                                label: 'Issues 地址',
                                url: _issuesUrl,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    GlassCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('致谢与开源归属', style: AppTypography.cardTitle),
                          const SizedBox(height: 8),
                          Text(
                            '• 动作演示媒体：© Gym visual (https://gymvisual.com/)\n'
                            '• 解剖热力图与动效参考：InlitX/GymMane (GNU GPL v3.0)\n'
                            '• 动作与功能思路参考：DuarteSantos8/openGym',
                            style: AppTypography.caption.copyWith(
                              color: colors.textSecondary,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
