import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import 'articles_page.dart';
import 'exam_page.dart';
import 'listen_page.dart';
import 'login_page.dart';
import 'question_list_page.dart';
import 'quiz_session.dart';
import 'report_page.dart';
import 'splash_page.dart';
import 'static_pages.dart';
import 'tips_page.dart';
import 'vip_page.dart';

/// 已下线功能（机构/课程/直播/图书）的链接类型与关键词：
/// banner 指向这些时一律过滤，不留死链接。
bool isOfflineLink(String linkType, String title) {
  final key = '${linkType.trim().toLowerCase()} $title';
  return key.contains('course') ||
      key.contains('institution') ||
      key.contains('book') ||
      key.contains('live') ||
      key.contains('课程') ||
      key.contains('机构') ||
      key.contains('图书') ||
      key.contains('直播') ||
      key.contains('报名') ||
      key.contains('教材') ||
      key.contains('商城');
}

/// 横幅链接分发：只保留在架功能，下线功能提示已下线。
Future<void> openBannerLink(
  BuildContext context, {
  required String linkType,
  required String linkValue,
  String title = '',
}) async {
  final type = linkType.trim().toLowerCase();
  final value = linkValue.trim();
  final id = int.tryParse(value);
  if (isOfflineLink(type, title)) {
    showSnack(context, '该功能已下线');
    return;
  }
  if (type == 'url' ||
      value.startsWith('http://') ||
      value.startsWith('https://')) {
    if (value.isNotEmpty) {
      await pushPage(context, Routes.h5,
          H5Page(url: value, title: title.isEmpty ? '详情' : title));
    }
    return;
  }
  if (type == 'article' && id != null) {
    await pushPage(context, Routes.articleDetail,
        ArticleDetailPage(articleId: id, title: title.isEmpty ? '文章' : title));
    return;
  }
  final key = '$type $value $title';
  Future<void> go(String route, Widget page) => pushPage(context, route, page);
  if (key.contains('exam') || key.contains('模考') || key.contains('模拟')) {
    await go(Routes.examIntro, const ExamIntroPage());
  } else if (key.contains('article') ||
      key.contains('指南') ||
      key.contains('文章') ||
      key.contains('新规') ||
      key.contains('换证')) {
    await go(Routes.articles, const ArticlesPage());
  } else if (key.contains('countdown') || key.contains('倒计时')) {
    await go(Routes.countdown, const CountdownPage());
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
  } else if (key.contains('question') ||
      key.contains('刷题') ||
      key.contains('题库') ||
      key.contains('练习')) {
    final subjectId = appState.subjectId;
    await startQuiz(
      context,
      title: '顺序刷题',
      mode: 'sequential',
      resumeKey: subjectId == null ? null : sequentialResumeKey(subjectId),
    );
  } else if (context.mounted) {
    showSnack(context, '该入口暂未开放');
  }
}

class _TheoryBundle {
  const _TheoryBundle({
    this.home = const HomeData(),
    this.subjects = const [],
    this.chapters = const [],
    this.stats,
    this.error,
  });
  final HomeData home;
  final List<Subject> subjects;
  final List<ChapterProgress> chapters;
  final UserStats? stats;
  final String? error;

  int get totalQuestions {
    if (stats != null && stats!.totalQuestions > 0) {
      return stats!.totalQuestions;
    }
    final subject =
        subjects.where((s) => s.id == appState.subjectId).firstOrNull;
    if (subject != null && subject.questionCount > 0) {
      return subject.questionCount;
    }
    return chapters.fold<int>(0, (a, c) => a + c.questionCount);
  }
}

/// 理论 Tab（刷题首页）：工种头（当前工种 + 切换工种/帮助）+ 运营横幅 +
/// 模考引导卡 + 入口网格 + 知识点进度 + 实用指南。
/// [onOpenChapters] 切到章节 Tab（章节练习入口不重复建页）。
class TheoryPage extends StatefulWidget {
  const TheoryPage({super.key, this.onOpenChapters});
  final VoidCallback? onOpenChapters;

  @override
  State<TheoryPage> createState() => _TheoryPageState();
}

class _TheoryPageState extends State<TheoryPage> {
  late Future<_TheoryBundle> _future;
  final _bannerController = PageController();
  int _bannerIndex = 0;
  Timer? _bannerTimer;
  int? _lastSubjectId;
  bool _lastLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _lastSubjectId = appState.subjectId;
    _lastLoggedIn = appState.isLoggedIn;
    _future = _load();
    appState.revision.addListener(_onStateChanged);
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
    appState.revision.removeListener(_onStateChanged);
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (appState.subjectId != _lastSubjectId ||
        appState.isLoggedIn != _lastLoggedIn) {
      _lastSubjectId = appState.subjectId;
      _lastLoggedIn = appState.isLoggedIn;
      if (mounted) setState(() => _future = _load());
    }
  }

  Future<_TheoryBundle> _load() async {
    final subjectId = appState.subjectId;
    HomeData home = const HomeData();
    List<Subject> subjects = const [];
    List<Chapter> chapters = const [];
    UserStats? stats;
    String? error;
    try {
      home = await appState.api.home();
    } catch (e) {
      error = errorMessage(e);
    }
    try {
      subjects = await appState.api.subjects();
    } catch (e) {
      error ??= errorMessage(e);
    }
    if (subjectId != null) {
      try {
        chapters = await appState.api.chapters(subjectId);
      } catch (_) {}
      if (appState.isLoggedIn) {
        try {
          stats = await appState.api.stats(subjectId);
        } catch (_) {}
      }
    }
    return _TheoryBundle(
      home: home,
      subjects: subjects,
      chapters: mergeChapterProgress(chapters, stats?.chapters ?? const []),
      stats: stats,
      error: (subjects.isEmpty && home.banners.isEmpty && chapters.isEmpty)
          ? error
          : null,
    );
  }

  void _retry() {
    appState.refreshConfig();
    setState(() => _future = _load());
  }

  Future<void> _afterReturn(Future<void> action) async {
    await action;
    if (mounted) setState(() => _future = _load());
  }

  String get _subjectTitle {
    final name = appState.subjectName;
    if (name.isEmpty) return '选择工种';
    return name.endsWith('考证') ? name : '$name考证';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: ListenableBuilder(
          listenable: appState.revision,
          builder: (context, _) => Align(
            alignment: Alignment.centerLeft,
            child: Text(_subjectTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ),
        ),
        actions: [
          _headerAction(
            icon: Icons.swap_horiz_outlined,
            label: '切换工种',
            onTap: () => pushPage(
                context, Routes.selectSubject, const SelectSubjectPage()),
          ),
          _headerAction(
            icon: Icons.headset_mic_outlined,
            label: '帮助',
            onTap: () => pushPage(context, Routes.faq, const FaqPage()),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: FutureBuilder<_TheoryBundle>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          final data = snapshot.data ?? const _TheoryBundle();
          final banners = data.home.banners
              .where((b) => !isOfflineLink(b.linkType, b.title))
              .toList();
          return RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (snapshot.hasError || data.error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.cloud_off_outlined,
                            color: AppColors.amberDark),
                        title:
                            Text(data.error ?? errorMessage(snapshot.error!)),
                        subtitle: const Text('下方入口仍可尝试，点此重试'),
                        trailing: const Icon(Icons.refresh),
                        onTap: _retry,
                      ),
                    ),
                  ),
                // 运营横幅：后台 banner 真实数据；无内容时自有文案卡（新规/模考引导）
                if (banners.isNotEmpty)
                  _bannerCarousel(banners)
                else
                  _ownBannerCard(),
                _examGuideCards(data),
                const SectionHeader(title: '刷题入口'),
                _entryGrid(data),
                _knowledgeCard(data),
                _countdownEntry(),
                if (data.home.articles.isNotEmpty) ...[
                  SectionHeader(
                    title: '实用指南',
                    actionLabel: '更多文章',
                    onAction: () => pushPage(
                        context, Routes.articles, const ArticlesPage()),
                  ),
                  for (final article in data.home.articles.take(5))
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: ListTile(
                        leading: const AppIcon(
                          icon: Icons.article_outlined,
                          colors: IconPalette.guide,
                          size: 40,
                        ),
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
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _headerAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: Colors.white),
            const SizedBox(height: 1),
            Text(label,
                style: const TextStyle(color: Colors.white, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  /// 无后台横幅时的自有运营卡：新规换证提醒 + 模考引导（真实功能入口，非广告）。
  Widget _ownBannerCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${appState.subjectName.isEmpty ? '电工' : appState.subjectName}免费刷题',
                  style: const TextStyle(
                      color: AppColors.amber,
                      fontSize: 21,
                      fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                const Text(
                  '新规提醒：特种作业证 6 年一换证，有效期内不单独复审。先刷题打基础，再模考检验。',
                  style: TextStyle(
                      color: Colors.white70, height: 1.5, fontSize: 12),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('立即刷题'),
                  onPressed: () {
                    final subjectId = appState.subjectId;
                    _afterReturn(startQuiz(
                      context,
                      title: '顺序刷题',
                      mode: 'sequential',
                      resumeKey: subjectId == null
                          ? null
                          : sequentialResumeKey(subjectId),
                    ));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const AppIcon(
            icon: Icons.bolt,
            colors: IconPalette.vip,
            size: 72,
          ),
        ],
      ),
    );
  }

  Widget _bannerCarousel(List<BannerItem> banners) {
    return Column(
      children: [
        SizedBox(
          height: 150,
          child: PageView.builder(
            controller: _bannerController,
            onPageChanged: (i) =>
                setState(() => _bannerIndex = i % banners.length),
            itemBuilder: (context, i) {
              final banner = banners[i % banners.length];
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => openBannerLink(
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
                        left: 18,
                        right: 18,
                        bottom: 16,
                        child: Text(
                          banner.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 6)
                            ],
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
                  margin:
                      const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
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

  /// 模考引导：左大卡（连续模考达标）+ 右两小卡（时间紧迫/时间充裕）。
  Widget _examGuideCards(_TheoryBundle data) {
    final subjectId = appState.subjectId;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 11,
              child: _guideCard(
                colors: const [Color(0xFF7FC4F5), Color(0xFF2B7CD3)],
                icon: Icons.show_chart,
                iconColors: IconPalette.sequential,
                title: '连续 3 次模考',
                subtitle: '80 分以上再去考试',
                actionLabel: '去考试',
                onTap: () => _afterReturn(
                    pushPage(context, Routes.examIntro, const ExamIntroPage())),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 10,
              child: Column(
                children: [
                  Expanded(
                    child: _guideCard(
                      colors: const [Color(0xFFFBD9C8), Color(0xFFF6A57A)],
                      icon: Icons.flash_on,
                      iconColors: IconPalette.highFreq,
                      badge: '急',
                      title: '时间紧迫',
                      subtitle: '快速通过 · 直接模考',
                      darkText: true,
                      onTap: () => _afterReturn(pushPage(
                          context, Routes.examIntro, const ExamIntroPage())),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _guideCard(
                      colors: const [Color(0xFFD6E6FB), Color(0xFF8FB6EC)],
                      icon: Icons.menu_book,
                      iconColors: IconPalette.chapter,
                      badge: '100',
                      title: '时间充裕',
                      subtitle: '扎实通过 · 顺序刷题',
                      darkText: true,
                      onTap: () => _afterReturn(startQuiz(
                        context,
                        title: '顺序刷题',
                        mode: 'sequential',
                        resumeKey: subjectId == null
                            ? null
                            : sequentialResumeKey(subjectId),
                        totalCount: data.totalQuestions > 0
                            ? data.totalQuestions
                            : null,
                      )),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guideCard({
    required List<Color> colors,
    required IconData icon,
    required List<Color> iconColors,
    String? badge,
    required String title,
    required String subtitle,
    String? actionLabel,
    bool darkText = false,
    required VoidCallback onTap,
  }) {
    final titleColor = darkText ? AppColors.textPrimary : Colors.white;
    final subColor = darkText ? AppColors.textSecondary : Colors.white70;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: TextStyle(
                            color: titleColor,
                            fontSize: 17,
                            fontWeight: FontWeight.w900)),
                  ),
                  AppIcon(
                      icon: icon, colors: iconColors, size: 44, badge: badge),
                ],
              ),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: TextStyle(
                      color: subColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              if (actionLabel != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(actionLabel,
                          style: const TextStyle(
                              color: Color(0xFF1668DC),
                              fontWeight: FontWeight.w800,
                              fontSize: 13)),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_circle_right_outlined,
                          size: 16, color: Color(0xFF1668DC)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _entryGrid(_TheoryBundle data) {
    final subjectId = appState.subjectId;
    final stats = data.stats;
    final sequentialSubtitle = appState.isLoggedIn && stats != null
        ? '${stats.answeredQuestions} / ${data.totalQuestions}'
        : (data.totalQuestions > 0 ? '共 ${data.totalQuestions} 题' : '断点续刷');
    Future<void> loginThen(Future<void> Function() action) async {
      if (await ensureLogin(context) && context.mounted) {
        await _afterReturn(action());
      }
    }

    final entries =
        <(IconData, List<Color>, String?, String, String, VoidCallback)>[
      if (appState.config.showVipEntry)
        (
          Icons.shield_outlined,
          IconPalette.vip,
          'VIP',
          'VIP 会员',
          '本期全部免费',
          () => pushPage(context, Routes.vip, const VipPage()),
        ),
      (
        Icons.description_outlined,
        IconPalette.sequential,
        null,
        '顺序练题',
        sequentialSubtitle,
        () => _afterReturn(startQuiz(
              context,
              title: '顺序刷题',
              mode: 'sequential',
              resumeKey:
                  subjectId == null ? null : sequentialResumeKey(subjectId),
              totalCount: data.totalQuestions > 0 ? data.totalQuestions : null,
            )),
      ),
      (
        Icons.headphones_outlined,
        IconPalette.listen,
        null,
        '懒人听题',
        '语音朗读题目解析',
        () => pushPage(context, Routes.listen, const ListenPage()),
      ),
      (
        Icons.check_circle_outline,
        IconPalette.judge,
        null,
        '判断小题库',
        '只刷判断题',
        () => _afterReturn(startQuiz(
              context,
              title: '判断小题库',
              mode: 'special',
              type: 'judge',
            )),
      ),
      (
        Icons.lightbulb_outline,
        IconPalette.tips,
        null,
        '答题技巧',
        '少丢冤枉分',
        () => pushPage(context, Routes.tips, const TipsPage()),
      ),
      (
        Icons.menu_book_outlined,
        IconPalette.chapter,
        null,
        '章节练习',
        '按章节逐个攻克',
        () => widget.onOpenChapters?.call(),
      ),
      (
        Icons.monitor_outlined,
        IconPalette.exam,
        '100',
        '模拟考试',
        '100 题 · 80 分及格',
        () => _afterReturn(
            pushPage(context, Routes.examIntro, const ExamIntroPage())),
      ),
      (
        Icons.assignment_outlined,
        IconPalette.records,
        null,
        '成绩单',
        '模考记录与趋势',
        () => loginThen(() =>
            pushPage(context, Routes.examRecords, const ExamRecordsPage())),
      ),
      (
        Icons.folder_off_outlined,
        IconPalette.wrong,
        null,
        '错题库',
        '答错自动收录',
        () => loginThen(() => pushPage(
            context, Routes.wrongBook, const QuestionListPage.wrong())),
      ),
      (
        Icons.folder_outlined,
        IconPalette.favorite,
        '藏',
        '收藏夹',
        '收藏的题目',
        () => loginThen(() => pushPage(
            context, Routes.favorites, const QuestionListPage.favorites())),
      ),
      (
        Icons.priority_high_outlined,
        IconPalette.highFreq,
        null,
        '高频错题',
        '反复错的题专练',
        () => loginThen(() => pushPage(
            context, Routes.wrongBook, const QuestionListPage.highFreqWrong())),
      ),
      (
        Icons.tune_outlined,
        IconPalette.custom,
        null,
        '自定义练习',
        '题型难度自选',
        () => _afterReturn(showCustomPractice(context)),
      ),
      (
        Icons.radio_button_checked_outlined,
        IconPalette.single,
        null,
        '单选专项',
        '只刷单选题',
        () => _afterReturn(startQuiz(
              context,
              title: '单选专项',
              mode: 'special',
              type: 'single',
            )),
      ),
      (
        Icons.check_box_outlined,
        IconPalette.multi,
        null,
        '多选专项',
        '只刷多选题',
        () => _afterReturn(startQuiz(
              context,
              title: '多选专项',
              mode: 'special',
              type: 'multi',
            )),
      ),
      (
        Icons.emoji_events_outlined,
        IconPalette.ranking,
        null,
        '排行榜',
        '模考成绩排行',
        () => pushPage(context, Routes.ranking, const RankingPage()),
      ),
      (
        Icons.bar_chart_outlined,
        IconPalette.report,
        null,
        '数据报告',
        '进度与正确率',
        () => _afterReturn(
            pushPage(context, Routes.report, const DataReportPage())),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 16,
          crossAxisSpacing: 8,
          mainAxisExtent: 108,
        ),
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final entry = entries[i];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: entry.$6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                AppIcon(
                    icon: entry.$1,
                    colors: entry.$2,
                    size: 54,
                    badge: entry.$3),
                const SizedBox(height: 7),
                Text(entry.$4,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(entry.$5,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _knowledgeCard(_TheoryBundle data) {
    final stats = data.stats;
    final loggedIn = appState.isLoggedIn && stats != null;
    final total = data.totalQuestions;
    final answered = stats?.answeredQuestions ?? 0;
    final ratio = total <= 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);
    final currentChapter =
        data.chapters.where((c) => !c.finished).firstOrNull ??
            data.chapters.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: '知识点练习'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                SizedBox(
                  width: 82,
                  height: 82,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: loggedIn ? ratio : 0,
                        strokeWidth: 8,
                        color: AppColors.amber,
                        backgroundColor: AppColors.divider,
                      ),
                      Center(
                        child: Text(
                          loggedIn ? '${(ratio * 100).round()}%' : '--',
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loggedIn ? '已刷 $answered / $total 题' : '共 $total 题',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        loggedIn
                            ? '正确率 ${stats.accuracy == null ? '--' : '${stats.accuracy!.round()}%'}'
                                '${currentChapter == null ? '' : ' · 当前：${currentChapter.name}'}'
                            : '登录后看刷题进度与正确率',
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          if (!appState.isLoggedIn) {
                            _afterReturn(ensureLogin(context).then((_) {}));
                          } else {
                            widget.onOpenChapters?.call();
                          }
                        },
                        child: Text(appState.isLoggedIn ? '去章节练习' : '登录后练习'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _countdownEntry() {
    return ListenableBuilder(
      listenable: appState.revision,
      builder: (context, _) {
        final date = appState.examDate;
        final days = date == null
            ? null
            : DateTime(date.year, date.month, date.day)
                .difference(DateTime.now().copyWith(
                    hour: 0,
                    minute: 0,
                    second: 0,
                    millisecond: 0,
                    microsecond: 0))
                .inDays;
        return Card(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ListTile(
            leading: const AppIcon(
              icon: Icons.timer_outlined,
              colors: IconPalette.countdown,
              size: 44,
            ),
            title: const Text('考试倒计时',
                style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(date == null
                ? '尚未设置考试日期'
                : days! < 0
                    ? '考试日期已过，点击重新设置'
                    : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} 考试'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  date == null || days! < 0 ? '设置' : '剩余 $days 天',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppColors.navy),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () =>
                pushPage(context, Routes.countdown, const CountdownPage()),
          ),
        );
      },
    );
  }
}
