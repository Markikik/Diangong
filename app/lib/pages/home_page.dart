import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'articles_page.dart';
import 'books_page.dart';
import 'courses_page.dart';
import 'exam_page.dart';
import 'institutions_page.dart';
import 'live_page.dart';
import 'login_page.dart';
import 'practical_page.dart';
import 'practice_page.dart';
import 'question_list_page.dart';
import 'splash_page.dart';
import 'vip_page.dart';

/// 首页 banner / 金刚区链接分发：link_type/link_value 或标题关键词映射到真实页面。
Future<void> openLink(
  BuildContext context, {
  required String linkType,
  required String linkValue,
  String title = '',
}) async {
  final type = linkType.trim().toLowerCase();
  final value = linkValue.trim();
  final id = int.tryParse(value);

  if (type == 'url' || value.startsWith('http://') || value.startsWith('https://')) {
    if (value.isNotEmpty) {
      await pushPage(context, Routes.h5, H5Page(url: value, title: title.isEmpty ? '详情' : title));
    }
    return;
  }
  switch (type) {
    case 'course':
      if (id != null) {
        await pushPage(context, Routes.courseDetail,
            CourseDetailPage(courseId: id, title: title.isEmpty ? '课程详情' : title));
        return;
      }
    case 'article':
      if (id != null) {
        await pushPage(context, Routes.articleDetail,
            ArticleDetailPage(articleId: id, title: title.isEmpty ? '文章' : title));
        return;
      }
    case 'institution':
      if (id != null) {
        await pushPage(context, Routes.institutionDetail,
            InstitutionDetailPage(institutionId: id, title: title.isEmpty ? '机构详情' : title));
        return;
      }
    case 'book':
      if (id != null) {
        await pushPage(context, Routes.bookDetail,
            BookDetailPage(bookId: id, title: title.isEmpty ? '图书详情' : title));
        return;
      }
    case 'live':
      if (id != null) {
        await pushPage(context, Routes.liveDetail,
            LiveDetailPage(roomId: id, title: title.isEmpty ? '直播详情' : title));
      } else {
        await pushPage(context, Routes.live, const LivePage());
      }
      return;
  }

  // 按类型名或标题关键词兜底映射
  final key = '$type $title';
  Future<void> go(String route, Widget page) => pushPage(context, route, page);
  if (key.contains('practice') || key.contains('刷题') || key.contains('题库')) {
    await go(Routes.practice, const PracticePage());
  } else if (key.contains('exam') || key.contains('模考') || key.contains('模拟')) {
    await go(Routes.examIntro, const ExamIntroPage());
  } else if (key.contains('practical') || key.contains('实操') || key.contains('接线')) {
    await go(Routes.practical, const PracticalPage());
  } else if (key.contains('live') || key.contains('直播')) {
    await go(Routes.live, const LivePage());
  } else if (key.contains('institution') || key.contains('机构') || key.contains('报名')) {
    await go(Routes.institutions, const InstitutionsPage());
  } else if (key.contains('book') || key.contains('图书') || key.contains('商城') || key.contains('教材')) {
    await go(Routes.books, const BooksPage());
  } else if (key.contains('course') || key.contains('课程') || key.contains('视频')) {
    await go(Routes.courses, const CoursesPage());
  } else if (key.contains('article') || key.contains('学习方法') || key.contains('文章')) {
    await go(Routes.articles, const ArticlesPage());
  } else if (key.contains('countdown') || key.contains('倒计时')) {
    await go(Routes.countdown, const CountdownPage());
  } else if (key.contains('tools') || key.contains('辅助') || key.contains('工具')) {
    await go(Routes.tools, const ToolsPage());
  } else if (key.contains('wrong') || key.contains('错题')) {
    if (await ensureLogin(context) && context.mounted) {
      await go(Routes.wrongBook, const QuestionListPage.wrong());
    }
  } else if (key.contains('favorite') || key.contains('收藏')) {
    if (await ensureLogin(context) && context.mounted) {
      await go(Routes.favorites, const QuestionListPage.favorites());
    }
  } else if (key.contains('ranking') || key.contains('排行')) {
    await go(Routes.ranking, const RankingPage());
  } else if (key.contains('vip') || key.contains('会员')) {
    if (appState.config.showVipEntry) {
      await go(Routes.vip, const VipPage());
    } else if (context.mounted) {
      showSnack(context, '本期全部免费，VIP 后期开通');
    }
  } else if (context.mounted) {
    showSnack(context, '该入口暂未开放');
  }
}

class _ShortcutEntry {
  const _ShortcutEntry(this.title, this.icon, this.linkType);
  final String title;
  final IconData icon;
  final String linkType;
}

const _fallbackShortcuts = <_ShortcutEntry>[
  _ShortcutEntry('理论刷题', Icons.edit_note_outlined, 'practice'),
  _ShortcutEntry('模拟考试', Icons.timer_outlined, 'exam'),
  _ShortcutEntry('实操接线', Icons.cable_outlined, 'practical'),
  _ShortcutEntry('视频课程', Icons.play_circle_outline, 'course_list'),
  _ShortcutEntry('直播课堂', Icons.live_tv_outlined, 'live'),
  _ShortcutEntry('机构报名', Icons.business_outlined, 'institution_list'),
  _ShortcutEntry('图书商城', Icons.menu_book_outlined, 'book_list'),
  _ShortcutEntry('学习方法', Icons.lightbulb_outline, 'article_list'),
];

IconData _iconForShortcut(Shortcut s) {
  final key = '${s.icon} ${s.linkType} ${s.title}';
  if (key.contains('exam') || key.contains('模考')) return Icons.timer_outlined;
  if (key.contains('practical') || key.contains('实操')) return Icons.cable_outlined;
  if (key.contains('live') || key.contains('直播')) return Icons.live_tv_outlined;
  if (key.contains('institution') || key.contains('机构')) {
    return Icons.business_outlined;
  }
  if (key.contains('book') || key.contains('图书')) return Icons.menu_book_outlined;
  if (key.contains('course') || key.contains('课程')) {
    return Icons.play_circle_outline;
  }
  if (key.contains('article') || key.contains('学习')) {
    return Icons.lightbulb_outline;
  }
  if (key.contains('wrong') || key.contains('错题')) return Icons.error_outline;
  if (key.contains('favorite') || key.contains('收藏')) return Icons.star_border;
  if (key.contains('vip') || key.contains('会员')) {
    return Icons.workspace_premium_outlined;
  }
  return Icons.edit_note_outlined;
}

/// 首页：banner / 金刚区 / 倒计时 / 推荐课程 / 学习文章。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<HomeData> _future;
  final _bannerController = PageController();
  int _bannerIndex = 0;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _future = appState.api.home();
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_bannerController.hasClients) return;
      final page = _bannerController.page?.round() ?? 0;
      _bannerController.animateToPage(
        page + 1,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  void _retry() {
    appState.refreshConfig();
    setState(() => _future = appState.api.home());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt, color: AppColors.amber),
            SizedBox(width: 6),
            Text('电工通'),
          ],
        ),
        actions: [
          ListenableBuilder(
            listenable: appState.revision,
            builder: (context, _) => TextButton.icon(
              onPressed: () => pushPage(
                  context, Routes.selectSubject, const SelectSubjectPage()),
              icon: const Icon(Icons.place_outlined,
                  color: Colors.white, size: 16),
              label: Text(
                [
                  if (appState.subjectName.isNotEmpty) appState.subjectName,
                  if (appState.province.isNotEmpty) appState.province,
                ].join(' · ').isEmpty
                    ? '选科目'
                    : [
                        if (appState.subjectName.isNotEmpty)
                          appState.subjectName,
                        if (appState.province.isNotEmpty) appState.province,
                      ].join(' · '),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                SizedBox(
                  height: 300,
                  child: ErrorView(
                    message: errorMessage(snapshot.error!),
                    onRetry: _retry,
                  ),
                ),
                const SectionHeader(title: '离线可用'),
                _shortcutGrid(context, const []),
                const CountdownCard(),
              ],
            );
          }
          final data = snapshot.data ?? const HomeData();
          return RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (data.banners.isNotEmpty) _bannerCarousel(data.banners),
                _shortcutGrid(context, data.shortcuts),
                const CountdownCard(),
                ListenableBuilder(
                  listenable: appState.revision,
                  builder: (context, _) {
                    if (!appState.config.showVipEntry) {
                      return const SizedBox.shrink();
                    }
                    return Card(
                      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      color: AppColors.navy,
                      child: ListTile(
                        leading: const Icon(Icons.workspace_premium_outlined,
                            color: AppColors.amber),
                        title: const Text('VIP 会员（预留）',
                            style: TextStyle(color: Colors.white)),
                        subtitle: const Text('本期全部免费，后期开通',
                            style: TextStyle(color: Colors.white70)),
                        trailing: const Icon(Icons.chevron_right,
                            color: Colors.white),
                        onTap: () =>
                            pushPage(context, Routes.vip, const VipPage()),
                      ),
                    );
                  },
                ),
                SectionHeader(
                  title: '推荐课程',
                  actionLabel: '全部课程',
                  onAction: () =>
                      pushPage(context, Routes.courses, const CoursesPage()),
                ),
                if (data.courses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('暂无推荐课程，去课程页看看',
                        style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  for (final course in data.courses.take(5))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: CourseCard(course: course),
                    ),
                SectionHeader(
                  title: '学习方法',
                  actionLabel: '更多文章',
                  onAction: () =>
                      pushPage(context, Routes.articles, const ArticlesPage()),
                ),
                if (data.articles.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('暂无文章，服务器添加后将在这里展示',
                        style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  for (final article in data.articles.take(5))
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: ListTile(
                        leading: const Icon(Icons.article_outlined,
                            color: AppColors.navy),
                        title: Text(article.title,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: article.category.isEmpty
                            ? null
                            : Text(article.category),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => pushPage(
                          context,
                          Routes.articleDetail,
                          ArticleDetailPage(
                              articleId: article.id, title: article.title),
                        ),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _bannerCarousel(List<BannerItem> banners) {
    return Column(
      children: [
        SizedBox(
          height: 158,
          child: PageView.builder(
            controller: _bannerController,
            onPageChanged: (i) => setState(() => _bannerIndex = i % banners.length),
            itemBuilder: (context, i) {
              final banner = banners[i % banners.length];
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => openLink(
                    context,
                    linkType: banner.linkType,
                    linkValue: banner.linkValue,
                    title: banner.title,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CoverImage(
                        url: banner.imageUrl,
                        icon: Icons.bolt,
                        borderRadius: 16,
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Text(
                          banner.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (banners.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < banners.length; i++)
                Container(
                  width: i == _bannerIndex ? 16 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                  decoration: BoxDecoration(
                    color: i == _bannerIndex
                        ? AppColors.amberDark
                        : AppColors.divider,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _shortcutGrid(BuildContext context, List<Shortcut> shortcuts) {
    final entries = shortcuts.isNotEmpty
        ? shortcuts
            .map((s) => (s.title, _iconForShortcut(s), s.linkType, s.linkValue))
            .toList()
        : _fallbackShortcuts
            .map((e) => (e.title, e.icon, e.linkType, ''))
            .toList();
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final entry = entries[i];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => openLink(
                context,
                linkType: entry.$3,
                linkValue: entry.$4,
                title: entry.$1,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.navy.withValues(alpha: 0.08),
                    foregroundColor: AppColors.navy,
                    child: Icon(entry.$2, size: 24),
                  ),
                  const SizedBox(height: 7),
                  Text(entry.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
