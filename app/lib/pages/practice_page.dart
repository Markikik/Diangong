import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'exam_page.dart';
import 'login_page.dart';
import 'practical_page.dart';
import 'question_list_page.dart';
import 'quiz_page.dart';
import 'splash_page.dart';

/// 刷题 Tab：顺序 / 章节 / 专项入口 + 模考 / 实操 / 错题 / 收藏。
class PracticePage extends StatefulWidget {
  const PracticePage({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  late Future<List<Chapter>> _chaptersFuture;
  String _specialType = '';
  int? _specialDifficulty;
  bool _loadingQuiz = false;

  @override
  void initState() {
    super.initState();
    _chaptersFuture = _loadChapters();
    appState.revision.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    appState.revision.removeListener(_onStateChanged);
    super.dispose();
  }

  int? _lastSubjectId;
  void _onStateChanged() {
    if (appState.subjectId != _lastSubjectId) {
      _lastSubjectId = appState.subjectId;
      if (mounted) setState(() => _chaptersFuture = _loadChapters());
    }
  }

  Future<List<Chapter>> _loadChapters() {
    _lastSubjectId = appState.subjectId;
    final id = appState.subjectId;
    if (id == null) return Future.value(const <Chapter>[]);
    return appState.api.chapters(id);
  }

  void _retryChapters() => setState(() => _chaptersFuture = _loadChapters());

  Future<void> _startQuiz({
    required String title,
    required String mode,
    int? chapterId,
    String? type,
    int? difficulty,
  }) async {
    final subjectId = appState.subjectId;
    if (subjectId == null) {
      showSnack(context, '请先选择科目');
      await pushPage(context, Routes.selectSubject, const SelectSubjectPage());
      return;
    }
    if (_loadingQuiz) return;
    setState(() => _loadingQuiz = true);
    try {
      final questions = await appState.api.questions(
        subjectId: subjectId,
        chapterId: chapterId,
        mode: mode,
        type: type,
        difficulty: difficulty,
      );
      if (!mounted) return;
      if (questions.isEmpty) {
        showSnack(context, '该范围暂无题目，换个入口试试');
        return;
      }
      await pushPage(
        context,
        Routes.quiz,
        QuizPage(title: title, questions: questions, mode: mode),
      );
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _loadingQuiz = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = ListenableBuilder(
      listenable: appState.revision,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.electrical_services_outlined,
                    color: AppColors.amber, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appState.subjectName.isEmpty
                            ? '尚未选择科目'
                            : appState.subjectName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        appState.province.isEmpty
                            ? '选择科目后开始刷题'
                            : '${appState.province} · 理论 + 实操',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => pushPage(context, Routes.selectSubject,
                      const SelectSubjectPage()),
                  child: const Text('切换'),
                ),
              ],
            ),
          ),
          const SectionHeader(title: '理论刷题'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _entryCard(
                    icon: Icons.format_list_numbered_outlined,
                    title: '顺序练习',
                    subtitle: '按题库顺序刷',
                    onTap: () => _startQuiz(title: '顺序练习', mode: 'sequential'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _entryCard(
                    icon: Icons.timer_outlined,
                    title: '模拟考试',
                    subtitle: '限时组卷判分',
                    onTap: () => pushPage(
                        context, Routes.examIntro, const ExamIntroPage()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _entryCard(
                    icon: Icons.cable_outlined,
                    title: '实操接线',
                    subtitle: '原理图 + 安全要点',
                    onTap: () => pushPage(
                        context, Routes.practical, const PracticalPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _entryCard(
                    icon: Icons.error_outline,
                    title: '错题本',
                    subtitle: '答错自动收录',
                    onTap: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.wrongBook,
                            const QuestionListPage.wrong());
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _entryCard(
                    icon: Icons.star_border,
                    title: '收藏夹',
                    subtitle: '收藏的题目',
                    onTap: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.favorites,
                            const QuestionListPage.favorites());
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _entryCard(
                    icon: Icons.emoji_events_outlined,
                    title: '排行榜',
                    subtitle: '模考成绩排行',
                    onTap: () => pushPage(
                        context, Routes.ranking, const RankingPage()),
                  ),
                ),
              ],
            ),
          ),
          if (_loadingQuiz)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LoadingView(message: '正在加载题目…'),
            ),
          const SectionHeader(title: '专项练习'),
          Card(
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
                          onSelected: (_) =>
                              setState(() => _specialType = entry.$1),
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
                        onSelected: (_) =>
                            setState(() => _specialDifficulty = null),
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
                      onPressed: _loadingQuiz
                          ? null
                          : () => _startQuiz(
                                title: '专项练习',
                                mode: 'special',
                                type: _specialType.isEmpty ? null : _specialType,
                                difficulty: _specialDifficulty,
                              ),
                      child: const Text('开始专项练习'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(title: '章节练习'),
          FutureBuilder<List<Chapter>>(
            future: _chaptersFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(height: 160, child: LoadingView());
              }
              if (snapshot.hasError) {
                return SizedBox(
                  height: 220,
                  child: ErrorView(
                    message: errorMessage(snapshot.error!),
                    onRetry: _retryChapters,
                  ),
                );
              }
              final chapters = snapshot.data ?? const <Chapter>[];
              if (chapters.isEmpty) {
                return SizedBox(
                  height: 180,
                  child: EmptyView(
                    message: appState.subjectId == null
                        ? '请先在上方选择科目'
                        : '该科目暂无章节数据',
                    icon: Icons.menu_book_outlined,
                    actionLabel: '刷新',
                    onAction: _retryChapters,
                  ),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < chapters.length; i++)
                    Card(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.navy,
                          foregroundColor: AppColors.amber,
                          child: Text('${i + 1}'),
                        ),
                        title: Text(chapters[i].name),
                        subtitle: chapters[i].questionCount > 0
                            ? Text('${chapters[i].questionCount} 题')
                            : null,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _startQuiz(
                          title: chapters[i].name,
                          mode: 'chapter',
                          chapterId: chapters[i].id,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
    // Tab 内嵌时同样带 AppBar，避免内容顶到状态栏
    return Scaffold(appBar: AppBar(title: const Text('刷题')), body: body);
  }

  Widget _entryCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.navy, size: 28),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}
