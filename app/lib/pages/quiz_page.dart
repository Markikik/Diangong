import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_page.dart';

/// 选项行（练习/模考共用）：judged 时显示对错色。
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.letter,
    required this.text,
    required this.selected,
    required this.onTap,
    this.judged = false,
    this.isCorrectAnswer = false,
  });
  final String letter;
  final String text;
  final bool selected;
  final VoidCallback? onTap;
  final bool judged;
  final bool isCorrectAnswer;

  @override
  Widget build(BuildContext context) {
    Color border = AppColors.divider;
    Color bg = Colors.white;
    Color badgeBg = AppColors.bg;
    Color badgeFg = AppColors.navy;
    if (judged && isCorrectAnswer) {
      border = AppColors.success;
      bg = AppColors.success.withValues(alpha: 0.08);
      badgeBg = AppColors.success;
      badgeFg = Colors.white;
    } else if (judged && selected && !isCorrectAnswer) {
      border = AppColors.danger;
      bg = AppColors.danger.withValues(alpha: 0.08);
      badgeBg = AppColors.danger;
      badgeFg = Colors.white;
    } else if (selected) {
      border = AppColors.navy;
      bg = AppColors.amber.withValues(alpha: 0.12);
      badgeBg = AppColors.navy;
      badgeFg = AppColors.amber;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border, width: selected || judged ? 1.6 : 1),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: badgeBg,
                  foregroundColor: badgeFg,
                  child: Text(letter,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
                if (judged && isCorrectAnswer)
                  const Icon(Icons.check_circle, color: AppColors.success)
                else if (judged && selected)
                  const Icon(Icons.cancel, color: AppColors.danger),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 答题卡弹窗（练习/模考共用）：格子颜色区分已答/对/错，点击跳题。
Future<void> showAnswerSheet(
  BuildContext context, {
  required int total,
  required int currentIndex,
  required Set<int> answered,
  Map<int, bool> correctness = const {},
  required ValueChanged<int> onJump,
}) {
  return showModalBottomSheet<void>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('答题卡',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                Text('已答 ${answered.length} / $total',
                    style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: total,
                itemBuilder: (context, i) {
                  final correct = correctness[i];
                  Color bg = Colors.white;
                  Color fg = AppColors.textPrimary;
                  if (correct == true) {
                    bg = AppColors.success;
                    fg = Colors.white;
                  } else if (correct == false) {
                    bg = AppColors.danger;
                    fg = Colors.white;
                  } else if (answered.contains(i)) {
                    bg = AppColors.navy;
                    fg = Colors.white;
                  }
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onJump(i);
                    },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: i == currentIndex
                              ? AppColors.amberDark
                              : AppColors.divider,
                          width: i == currentIndex ? 2.2 : 1,
                        ),
                      ),
                      child: Text('${i + 1}',
                          style: TextStyle(
                              color: fg, fontWeight: FontWeight.w600)),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 理论刷题答题页：单选/判断即时判分，多选提交判分；解析、收藏、答题卡跳题。
/// 未登录可本地练习；登录后答题记录同步服务端（自动进错题本）。
class QuizPage extends StatefulWidget {
  const QuizPage({
    super.key,
    required this.title,
    required this.questions,
    this.mode = 'sequential',
    this.initialIndex = 0,
  });
  final String title;
  final List<Question> questions;
  final String mode;
  final int initialIndex;

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late int _index;
  final Map<int, Set<String>> _chosen = {};
  final Map<int, bool> _judged = {};
  final Map<int, bool> _correct = {};
  final Map<int, bool> _favorited = {};
  bool _recordHintShown = false;

  Question get _question => widget.questions[_index];
  Set<String> get _currentChosen => _chosen[_index] ?? <String>{};
  bool get _isJudged => _judged[_index] ?? false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.questions.length - 1);
    for (var i = 0; i < widget.questions.length; i++) {
      final fav = widget.questions[i].favorited;
      if (fav != null) _favorited[i] = fav;
    }
  }

  bool _isCorrect(Question q, Set<String> chosen) {
    if (q.answer.isEmpty) return false;
    return chosen.length == q.answer.length && chosen.containsAll(q.answer);
  }

  Future<void> _judge() async {
    final q = _question;
    final chosen = _currentChosen;
    if (chosen.isEmpty) return;
    setState(() {
      _judged[_index] = true;
      _correct[_index] = _isCorrect(q, chosen);
    });
    if (appState.isLoggedIn) {
      try {
        final result = await appState.api.submitAnswer(
          question: q,
          chosen: chosen.toList()..sort(),
          mode: widget.mode,
        );
        if (mounted) {
          setState(() => _correct[_index] = result.correct);
        }
      } catch (e) {
        if (mounted) showSnack(context, '记录同步失败：${errorMessage(e)}');
      }
    } else if (!_recordHintShown) {
      _recordHintShown = true;
      if (mounted) {
        showSnack(context, '未登录为本地练习，登录后同步错题与记录');
      }
    }
  }

  void _tapOption(String letter) {
    if (_isJudged) return;
    setState(() {
      final set = _chosen.putIfAbsent(_index, () => <String>{});
      if (_question.isMulti) {
        if (!set.remove(letter)) set.add(letter);
      } else {
        set
          ..clear()
          ..add(letter);
      }
    });
    if (!_question.isMulti) _judge();
  }

  Future<void> _toggleFavorite() async {
    if (!await ensureLogin(context) || !mounted) return;
    try {
      final favorited = await appState.api.toggleFavorite(_question.id);
      if (!mounted) return;
      setState(() => _favorited[_index] = favorited);
      showSnack(context, favorited ? '已加入收藏夹' : '已取消收藏');
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final options = q.effectiveOptions;
    final correctCount = _correct.values.where((v) => v).length;
    final answeredCount = _judged.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: Icon((_favorited[_index] ?? false)
                ? Icons.star
                : Icons.star_border),
            color: (_favorited[_index] ?? false) ? AppColors.amber : null,
            tooltip: '收藏本题',
            onPressed: _toggleFavorite,
          ),
          IconButton(
            icon: const Icon(Icons.grid_view_outlined),
            tooltip: '答题卡',
            onPressed: () => showAnswerSheet(
              context,
              total: widget.questions.length,
              currentIndex: _index,
              answered: _judged.keys.toSet(),
              correctness: _correct,
              onJump: (i) => setState(() => _index = i),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: widget.questions.isEmpty
                ? 0
                : (_index + 1) / widget.questions.length,
            color: AppColors.amber,
            backgroundColor: AppColors.divider,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    TagChip(label: q.typeLabel),
                    const SizedBox(width: 8),
                    if (q.difficulty > 0)
                      TagChip(
                        label: '难度 ${'★' * q.difficulty.clamp(1, 5)}',
                        color: AppColors.amberDark,
                      ),
                    const Spacer(),
                    Text(
                      '${_index + 1} / ${widget.questions.length} · 答对 $correctCount/$answeredCount',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(q.stem,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, height: 1.5)),
                const SizedBox(height: 18),
                for (var i = 0; i < options.length; i++)
                  OptionTile(
                    letter: String.fromCharCode(65 + i),
                    text: options[i],
                    selected:
                        _currentChosen.contains(String.fromCharCode(65 + i)),
                    judged: _isJudged,
                    isCorrectAnswer:
                        q.answer.contains(String.fromCharCode(65 + i)),
                    onTap: () => _tapOption(String.fromCharCode(65 + i)),
                  ),
                if (q.isMulti && !_isJudged)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FilledButton(
                      onPressed: _currentChosen.isEmpty ? null : _judge,
                      child: const Text('提交答案'),
                    ),
                  ),
                if (_isJudged) ...[
                  const SizedBox(height: 8),
                  Card(
                    color: (_correct[_index] ?? false)
                        ? AppColors.success.withValues(alpha: 0.07)
                        : AppColors.danger.withValues(alpha: 0.07),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                (_correct[_index] ?? false)
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color: (_correct[_index] ?? false)
                                    ? AppColors.success
                                    : AppColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                (_correct[_index] ?? false) ? '回答正确' : '回答错误',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                              const SizedBox(width: 12),
                              Text('正确答案：${q.answer.join('、')}',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                          if (q.explanation.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            const Text('解析',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(q.explanation,
                                style: const TextStyle(height: 1.6)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _index > 0
                          ? () => setState(() => _index--)
                          : null,
                      child: const Text('上一题'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _index < widget.questions.length - 1
                          ? () => setState(() => _index++)
                          : () => showAnswerSheet(
                                context,
                                total: widget.questions.length,
                                currentIndex: _index,
                                answered: _judged.keys.toSet(),
                                correctness: _correct,
                                onJump: (i) => setState(() => _index = i),
                              ),
                      child: Text(
                          _index < widget.questions.length - 1 ? '下一题' : '查看答题卡'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
