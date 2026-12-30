import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import 'quiz_session.dart';
import 'splash_page.dart';

/// 章节 Tab：当前工种章节练习列表（真实进度）+ 专项练习（题型/难度）。
class ChapterPage extends StatefulWidget {
  const ChapterPage({super.key});

  @override
  State<ChapterPage> createState() => _ChapterPageState();
}

class _ChapterBundle {
  const _ChapterBundle({this.chapters = const [], this.stats, this.error});
  final List<ChapterProgress> chapters;
  final UserStats? stats;
  final String? error;
}

class _ChapterPageState extends State<ChapterPage> {
  late Future<_ChapterBundle> _future;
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

  Future<_ChapterBundle> _load() async {
    final subjectId = appState.subjectId;
    if (subjectId == null) return const _ChapterBundle();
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
    return _ChapterBundle(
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: appState.revision,
          builder: (context, _) => Text(appState.subjectName.isEmpty
              ? '章节练习'
              : '章节 · ${appState.subjectName}'),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => pushPage(
                context, Routes.selectSubject, const SelectSubjectPage()),
            icon: const Icon(Icons.swap_horiz_outlined,
                color: Colors.white, size: 18),
            label: const Text('切换工种',
                style: TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ],
      ),
      body: FutureBuilder<_ChapterBundle>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data ?? const _ChapterBundle();
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final total =
              data.chapters.fold<int>(0, (a, c) => a + c.questionCount);
          final answered =
              data.chapters.fold<int>(0, (a, c) => a + c.answeredCount);
          return RefreshIndicator(
            onRefresh: () async => _retry(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _progressHeader(total, answered, data),
                const SectionHeader(title: '专项练习'),
                _specialCard(),
                const SectionHeader(title: '章节练习'),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: LoadingView(message: '正在加载章节…'),
                  )
                else if (data.error != null && data.chapters.isEmpty)
                  SizedBox(
                    height: 220,
                    child: ErrorView(message: data.error!, onRetry: _retry),
                  )
                else if (data.chapters.isEmpty)
                  SizedBox(
                    height: 190,
                    child: EmptyView(
                      message:
                          appState.subjectId == null ? '请先选择工种' : '该科目暂无章节数据',
                      icon: Icons.menu_book_outlined,
                      actionLabel: appState.subjectId == null ? '选择工种' : '刷新',
                      onAction: appState.subjectId == null
                          ? () => pushPage(context, Routes.selectSubject,
                              const SelectSubjectPage())
                          : _retry,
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

  Widget _progressHeader(int total, int answered, _ChapterBundle data) {
    final loggedIn = appState.isLoggedIn && data.stats != null;
    final ratio = total <= 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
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
          const AppIcon(
              icon: Icons.menu_book, colors: IconPalette.chapter, size: 56),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loggedIn ? '总进度 $answered / $total 题' : '共 $total 题',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: loggedIn ? ratio : 0,
                    minHeight: 8,
                    color: AppColors.amber,
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  loggedIn
                      ? '完成 ${(ratio * 100).round()}% · 按章节逐个攻克'
                      : '登录后显示每章已刷进度',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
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
