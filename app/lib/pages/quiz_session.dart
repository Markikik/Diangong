import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'quiz_page.dart';
import 'splash_page.dart';

/// 刷题分页大小：顺序/章节/专项均按页拉取，不一次拉全部题量。
const quizPageSize = 50;

/// 顺序刷题断点 key（每科目一份）。
String sequentialResumeKey(int subjectId) => 'seq_$subjectId';

/// 章节刷题断点 key（每科目每章节一份）。
String chapterResumeKey(int subjectId, int chapterId) =>
    'chapter_${subjectId}_$chapterId';

/// 统一刷题入口：校验科目 → 断点续刷提示（继续/重开）→ 按页拉题 → 进答题页。
/// 返回时 Future 完成，调用方可据此刷新进度数据。
Future<void> startQuiz(
  BuildContext context, {
  required String title,
  required String mode,
  int? chapterId,
  String? type,
  int? difficulty,
  String? resumeKey,
  int? totalCount,
}) async {
  final subjectId = appState.subjectId;
  if (subjectId == null) {
    showSnack(context, '请先选择科目');
    await pushPage(context, Routes.selectSubject, const SelectSubjectPage());
    return;
  }

  var startPage = 1;
  var initialIndex = 0;
  final progress = resumeKey == null ? 0 : appState.quizProgress(resumeKey);
  if (progress > 0) {
    if (!context.mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text('上次刷到第 ${progress + 1} 题，继续上次进度还是重新开始？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('restart'),
            child: const Text('重新开始'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('continue'),
            child: const Text('继续刷题'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'restart') {
      await appState.clearQuizProgress(resumeKey!);
    } else {
      // 直接定位到断点所在页拉取，不必把前面的页全部重拉。
      startPage = progress ~/ quizPageSize + 1;
      initialIndex = progress % quizPageSize;
    }
  }

  Future<List<Question>> loadPage(int page) => appState.api.questions(
        subjectId: subjectId,
        chapterId: chapterId,
        mode: mode,
        type: type,
        difficulty: difficulty,
        page: page,
        pageSize: quizPageSize,
      );

  List<Question> questions;
  try {
    questions = await loadPage(startPage);
    if (questions.isEmpty && startPage > 1) {
      // 题库变动导致断点越界：清断点从头开始。
      if (resumeKey != null) await appState.clearQuizProgress(resumeKey);
      startPage = 1;
      initialIndex = 0;
      questions = await loadPage(1);
    }
  } catch (e) {
    if (context.mounted) showSnack(context, errorMessage(e));
    return;
  }
  if (!context.mounted) return;
  if (questions.isEmpty) {
    showSnack(context, '该范围暂无题目，换个入口试试');
    return;
  }
  if (initialIndex >= questions.length) initialIndex = questions.length - 1;
  await pushPage(
    context,
    Routes.quiz,
    QuizPage(
      title: title,
      questions: questions,
      mode: mode,
      initialIndex: initialIndex,
      loader: loadPage,
      initialPage: startPage,
      pageSize: quizPageSize,
      baseOffset: (startPage - 1) * quizPageSize,
      totalCount: totalCount,
      resumeKey: resumeKey,
    ),
  );
}

/// 自定义练习：选题型/难度后开刷（首页金刚区与刷题页共用）。
Future<void> showCustomPractice(BuildContext context) async {
  var type = '';
  int? difficulty;
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheetState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('自定义练习',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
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
                      selected: type == entry.$1,
                      onSelected: (_) => setSheetState(() => type = entry.$1),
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
                    selected: difficulty == null,
                    onSelected: (_) => setSheetState(() => difficulty = null),
                  ),
                  for (final entry in const [(1, '简单'), (2, '中等'), (3, '困难')])
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: difficulty == entry.$1,
                      onSelected: (_) =>
                          setSheetState(() => difficulty = entry.$1),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: () => Navigator.of(sheetContext).pop(true),
                child: const Text('开始练习'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final typeLabel = switch (type) {
    'single' => '单选',
    'multi' => '多选',
    'judge' => '判断',
    _ => '全部题型',
  };
  final diffLabel = switch (difficulty) {
    1 => ' · 简单',
    2 => ' · 中等',
    3 => ' · 困难',
    _ => '',
  };
  await startQuiz(
    context,
    title: '自定义练习（$typeLabel$diffLabel）',
    mode: 'special',
    type: type.isEmpty ? null : type,
    difficulty: difficulty,
  );
}

/// 章节进度行（首页知识点区 / 刷题页章节列表共用）：进度条 + 已刷/总题数 + 免费标。
class ChapterProgressTile extends StatelessWidget {
  const ChapterProgressTile({
    super.key,
    required this.index,
    required this.chapter,
    required this.loggedIn,
    required this.onTap,
  });
  final int index;
  final ChapterProgress chapter;
  final bool loggedIn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor:
                    chapter.finished ? AppColors.success : AppColors.navy,
                foregroundColor: Colors.white,
                child: chapter.finished
                    ? const Icon(Icons.check, size: 16)
                    : Text('${index + 1}',
                        style: const TextStyle(fontSize: 13)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(chapter.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 8),
                        const TagChip(label: '免费', color: AppColors.amberDark),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: loggedIn ? chapter.ratio : 0,
                      minHeight: 6,
                      color: AppColors.amber,
                      backgroundColor: AppColors.divider,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      loggedIn
                          ? '已刷 ${chapter.answeredCount} / ${chapter.questionCount} 题'
                          : '共 ${chapter.questionCount} 题 · 登录后看进度',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
