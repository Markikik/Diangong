import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'exam_page.dart';
import 'login_page.dart';
import 'question_list_page.dart';
import 'quiz_session.dart';
import 'splash_page.dart';
import 'vip_page.dart';

/// 刷题 Tab：模考引导大卡 + 入口网格 + 专项练习 + 章节练习（带进度）。
class PracticePage extends StatefulWidget {
  const PracticePage({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticeBundle {
  const _PracticeBundle({this.chapters = const [], this.stats, this.error});
  final List<ChapterProgress> chapters;
  final UserStats? stats;
  final String? error;

  int get totalQuestions {
    if (stats != null && stats!.totalQuestions > 0)
      return stats!.totalQuestions;
    return chapters.fold<int>(0, (a, c) => a + c.questionCount);
  }
}

class _PracticePageState extends State<PracticePage> {
  late Future<_PracticeBundle> _future;
  final _chapterSectionKey = GlobalKey();
  String _specialType = '';
  int? _specialDifficulty;
  int? _lastSubjectId;
  bool _lastLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _lastSubjectId = appState.subjectId;
    _lastLoggedIn = appState.isLoggedIn;
    _future = _load();
    appState.revision.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    appState.revision.removeListener(_onStateChanged);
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

  Future<_PracticeBundle> _load() async {
    final subjectId = appState.subjectId;
    if (subjectId == null) return const _PracticeBundle();
    List<Chapter> chapters = const [];
    UserStats? stats;
    String? error;
    try {
      chapters = await appState.api.chapters(subjectId);
    } catch (e) {
      error = errorMessage(e);
    }
    if (appState.isLoggedIn) {
      try {
        stats = await appState.api.stats(subjectId);
      } catch (_) {}
    }
    return _PracticeBundle(
      chapters: mergeChapterProgress(chapters, stats?.chapters ?? const []),
      stats: stats,
      error: error,
    );
  }

  void _retry() => setState(() => _future = _load());

  Future<void> _afterReturn(Future<void> action) async {
    await action;
    if (mounted) _retry();
  }

  void _scrollToChapters() {
    final ctx = _chapterSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('刷题')),
      body: FutureBuilder<_PracticeBundle>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data ?? const _PracticeBundle();
          final loading = snapshot.connectionState == ConnectionState.waiting;
          return RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _examGuideCard(data),
                _subjectLine(),
                const SectionHeader(title: '刷题入口'),
                _entryGrid(data),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: LoadingView(message: '正在加载题库数据…'),
                  ),
                const SectionHeader(title: '专项练习'),
                _specialCard(),
                SectionHeader(
                  key: _chapterSectionKey,
                  title: '章节练习',
                ),
                if (!loading && data.error != null)
                  SizedBox(
                    height: 200,
                    child: ErrorView(message: data.error!, onRetry: _retry),
                  )
                else if (!loading && data.chapters.isEmpty)
                  SizedBox(
                    height: 170,
                    child: EmptyView(
                      message:
                          appState.subjectId == null ? '请先选择科目' : '该科目暂无章节数据',
                      icon: Icons.menu_book_outlined,
                      actionLabel: '刷新',
                      onAction: _retry,
                    ),
                  )
                else
                  for (var i = 0; i < data.chapters.length; i++)
                    ChapterProgressTile(
                      index: i,
                      chapter: data.chapters[i],
                      loggedIn: appState.isLoggedIn,
                      onTap: () {
                        final subjectId = appState.subjectId;
                        _afterReturn(startQuiz(
                          context,
                          title: data.chapters[i].name,
                          mode: 'chapter',
                          chapterId: data.chapters[i].id,
                          resumeKey: subjectId == null
                              ? null
                              : chapterResumeKey(
                                  subjectId, data.chapters[i].id),
                          totalCount: data.chapters[i].questionCount > 0
                              ? data.chapters[i].questionCount
                              : null,
                        ));
                      },
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _examGuideCard(_PracticeBundle data) {
    final subjectId = appState.subjectId;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timer_outlined, color: AppColors.amber, size: 30),
              SizedBox(width: 12),
              Expanded(
                child: Text('先模考达标，再上考场',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '模拟考试 100 题、80 分及格。连续几次模考都稳定在 80 分以上，再去正式考试更稳妥；错题会自动收进错题本。',
            style: TextStyle(color: Colors.white70, height: 1.6, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.flash_on_outlined, size: 18),
                  label: const Text('时间紧迫 · 直接模考'),
                  onPressed: () => _afterReturn(pushPage(
                      context, Routes.examIntro, const ExamIntroPage())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  icon: const Icon(Icons.menu_book_outlined, size: 18),
                  label: const Text('时间充裕 · 顺序刷题打基础'),
                  onPressed: () => _afterReturn(startQuiz(
                    context,
                    title: '顺序刷题',
                    mode: 'sequential',
                    resumeKey: subjectId == null
                        ? null
                        : sequentialResumeKey(subjectId),
                    totalCount:
                        data.totalQuestions > 0 ? data.totalQuestions : null,
                  )),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _subjectLine() {
    return ListenableBuilder(
      listenable: appState.revision,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(
          children: [
            const Icon(Icons.electrical_services_outlined,
                color: AppColors.navy, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                [
                  if (appState.subjectName.isNotEmpty) appState.subjectName,
                  if (appState.province.isNotEmpty) appState.province,
                ].join(' · ').isEmpty
                    ? '尚未选择科目'
                    : [
                        if (appState.subjectName.isNotEmpty)
                          appState.subjectName,
                        if (appState.province.isNotEmpty) appState.province,
                      ].join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: () => pushPage(
                  context, Routes.selectSubject, const SelectSubjectPage()),
              child: const Text('切换科目'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _entryGrid(_PracticeBundle data) {
    final subjectId = appState.subjectId;
    final stats = data.stats;
    final sequentialSubtitle = appState.isLoggedIn && stats != null
        ? '已刷 ${stats.answeredQuestions} / ${data.totalQuestions} 题'
        : (data.totalQuestions > 0
            ? '共 ${data.totalQuestions} 题 · 登录后看进度'
            : '按题库顺序刷，支持断点续刷');
    final entries = <(IconData, String, String, VoidCallback)>[
      (
        Icons.format_list_numbered_outlined,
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
        Icons.check_circle_outline,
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
        Icons.radio_button_checked_outlined,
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
        Icons.menu_book_outlined,
        '章节练习',
        '按章节逐个攻克',
        _scrollToChapters,
      ),
      (
        Icons.timer_outlined,
        '模拟考试',
        '100 题 · 80 分及格',
        () => _afterReturn(
            pushPage(context, Routes.examIntro, const ExamIntroPage())),
      ),
      (
        Icons.error_outline,
        '错题库',
        '答错自动收录',
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(pushPage(
                context, Routes.wrongBook, const QuestionListPage.wrong()));
          }
        },
      ),
      (
        Icons.star_border,
        '收藏夹',
        '收藏的题目',
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(pushPage(
                context, Routes.favorites, const QuestionListPage.favorites()));
          }
        },
      ),
      (
        Icons.assignment_outlined,
        '成绩单',
        '模考记录与趋势',
        () async {
          if (await ensureLogin(context) && context.mounted) {
            await _afterReturn(
                pushPage(context, Routes.examRecords, const ExamRecordsPage()));
          }
        },
      ),
      (
        Icons.emoji_events_outlined,
        '排行榜',
        '模考成绩排行',
        () => pushPage(context, Routes.ranking, const RankingPage()),
      ),
      if (appState.config.showVipEntry)
        (
          Icons.workspace_premium_outlined,
          'VIP 会员',
          '本期全部免费，后期开通',
          () => pushPage(context, Routes.vip, const VipPage()),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 104,
        ),
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final entry = entries[i];
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: entry.$4,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(entry.$1, color: AppColors.navy, size: 26),
                    const SizedBox(height: 8),
                    Text(entry.$2,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(entry.$3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _specialCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('题型', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in const [
                  ('', '全部题型'),
                  ('single', '单选题'),
                  ('multi', '多选题'),
                  ('judge', '判断题'),
                ])
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _specialType == entry.$1,
                    onSelected: (_) => setState(() => _specialType = entry.$1),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('难度', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('全部难度'),
                  selected: _specialDifficulty == null,
                  onSelected: (_) => setState(() => _specialDifficulty = null),
                ),
                for (final entry in const [(1, '简单'), (2, '中等'), (3, '困难')])
                  ChoiceChip(
                    label: Text(entry.$2),
                    selected: _specialDifficulty == entry.$1,
                    onSelected: (_) =>
                        setState(() => _specialDifficulty = entry.$1),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _afterReturn(startQuiz(
                  context,
                  title: '专项练习',
                  mode: 'special',
                  type: _specialType.isEmpty ? null : _specialType,
                  difficulty: _specialDifficulty,
                )),
                child: const Text('开始专项练习'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
