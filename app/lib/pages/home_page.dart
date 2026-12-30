import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'articles_page.dart';
import 'exam_page.dart';
import 'login_page.dart';
import 'question_list_page.dart';
import 'quiz_session.dart';
import 'report_page.dart';
import 'splash_page.dart';
import 'vip_page.dart';

/// 已下线功能（机构/课程/直播/图书）的链接类型与关键词：
/// banner/shortcut 指向这些时一律过滤，不留死链接。
bool _isOfflineLink(String linkType, String title) {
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

/// 首页 banner 链接分发：只保留在架功能，下线功能提示已下线。
Future<void> openLink(
  BuildContext context, {
  required String linkType,
  required String linkValue,
  String title = '',
}) async {
  final type = linkType.trim().toLowerCase();
  final value = linkValue.trim();
  final id = int.tryParse(value);

  if (_isOfflineLink(type, title)) {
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

  final key = '$type $title';
  Future<void> go(String route, Widget page) => pushPage(context, route, page);
  if (key.contains('exam') || key.contains('模考') || key.contains('模拟')) {
    await go(Routes.examIntro, const ExamIntroPage());
  } else if (key.contains('article') ||
      key.contains('指南') ||
      key.contains('文章')) {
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
  } else if (key.contains('practice') ||
      key.contains('刷题') ||
      key.contains('题库')) {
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

class _HomeBundle {
  const _HomeBundle({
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
    if (stats != null && stats!.totalQuestions > 0)
      return stats!.totalQuestions;
    final sum = chapters.fold<int>(0, (a, c) => a + c.questionCount);
    return sum;
  }
}

/// 首页：科目横滑 tab + 倒计时入口 + 金刚区（10 入口）+ 知识点练习卡与章节进度。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<_HomeBundle> _future;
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

  Future<_HomeBundle> _load() async {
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
    return _HomeBundle(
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
                appState.province.isEmpty ? '选省份' : appState.province,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<_HomeBundle>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          final data = snapshot.data ?? const _HomeBundle();
          final banners = data.home.banners
              .where((b) => !_isOfflineLink(b.linkType, b.title))
              .toList();
          return RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _subjectTabs(data.subjects),
                _countdownEntry(),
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
                if (banners.isNotEmpty) _bannerCarousel(banners),
                _kingGrid(data),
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
                _knowledgeCard(data),
                const SectionHeader(title: '章节练习'),
                if (data.chapters.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('暂无章节数据，请确认已选择科目并下拉刷新',
                        style: TextStyle(color: AppColors.textSecondary)),
                  )
                else
                  for (var i = 0; i < data.chapters.length; i++)
                    ChapterProgressTile(
                      index: i,
                      chapter: data.chapters[i],
                      loggedIn: appState.isLoggedIn,
                      onTap: () => _startChapter(data.chapters[i]),
                    ),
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
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _subjectTabs(List<Subject> subjects) {
    if (subjects.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                appState.subjectName.isEmpty ? '尚未选择科目' : appState.subjectName,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => pushPage(
                  context, Routes.selectSubject, const SelectSubjectPage()),
              child: const Text('选择科目'),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        children: [
          for (final subject in subjects)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ChoiceChip(
                label: Text(subject.name),
                selected: appState.subjectId == subject.id,
                onSelected: (_) async {
                  if (appState.subjectId == subject.id) return;
                  await appState.saveSelection(
                    subjectId: subject.id,
                    subjectName: subject.name,
                    province: appState.province,
                  );
                },
              ),
            ),
        ],
      ),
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
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ListTile(
            leading:
                const Icon(Icons.timer_outlined, color: AppColors.amberDark),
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

  void _startChapter(ChapterProgress chapter) {
    final subjectId = appState.subjectId;
    _afterReturn(startQuiz(
      context,
      title: chapter.name,
      mode: 'chapter',
      chapterId: chapter.id,
      resumeKey:
          subjectId == null ? null : chapterResumeKey(subjectId, chapter.id),
      totalCount: chapter.questionCount > 0 ? chapter.questionCount : null,
    ));
  }

  Widget _kingGrid(_HomeBundle data) {
    final subjectId = appState.subjectId;
    final entries = <(String, IconData, VoidCallback)>[
      (
        '智能刷题',
        Icons.edit_note_outlined,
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
        '模拟试卷',
        Icons.timer_outlined,
        () => _afterReturn(
            pushPage(context, Routes.examIntro, const ExamIntroPage())),
      ),
      (
        '高频错题',
        Icons.priority_high_outlined,
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(pushPage(context, Routes.wrongBook,
                const QuestionListPage.highFreqWrong()));
          }
        },
      ),
      (
        '自定义练习',
        Icons.tune_outlined,
        () => _afterReturn(showCustomPractice(context)),
      ),
      (
        '实用指南',
        Icons.lightbulb_outline,
        () => pushPage(context, Routes.articles, const ArticlesPage()),
      ),
      (
        '错题本',
        Icons.error_outline,
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(pushPage(
                context, Routes.wrongBook, const QuestionListPage.wrong()));
          }
        },
      ),
      (
        '我的收藏',
        Icons.star_border,
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(pushPage(
                context, Routes.favorites, const QuestionListPage.favorites()));
          }
        },
      ),
      (
        '成绩单',
        Icons.assignment_outlined,
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(
                pushPage(context, Routes.examRecords, const ExamRecordsPage()));
          }
        },
      ),
      (
        '排行榜',
        Icons.emoji_events_outlined,
        () => pushPage(context, Routes.ranking, const RankingPage()),
      ),
      (
        '数据报告',
        Icons.bar_chart_outlined,
        () => _afterReturn(
            pushPage(context, Routes.report, const DataReportPage())),
      ),
    ];
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 14,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final entry = entries[i];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: entry.$3,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: AppColors.navy.withValues(alpha: 0.08),
                    foregroundColor: AppColors.navy,
                    child: Icon(entry.$2, size: 23),
                  ),
                  const SizedBox(height: 6),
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

  Widget _knowledgeCard(_HomeBundle data) {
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
                          } else if (currentChapter != null) {
                            _startChapter(currentChapter);
                          } else {
                            final subjectId = appState.subjectId;
                            _afterReturn(startQuiz(
                              context,
                              title: '顺序刷题',
                              mode: 'sequential',
                              resumeKey: subjectId == null
                                  ? null
                                  : sequentialResumeKey(subjectId),
                              totalCount: total > 0 ? total : null,
                            ));
                          }
                        },
                        child: Text(appState.isLoggedIn ? '开始练习' : '登录后练习'),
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
                  borderRadius: BorderRadius.circular(14),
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
                        borderRadius: 14,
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
}
