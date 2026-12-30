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
              border: Border.all(
                  color: border, width: selected || judged ? 1.6 : 1),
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
                Expanded(
                    child: Text(text, style: const TextStyle(fontSize: 15))),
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
/// [baseOffset] 为分页续刷时已加载题目的起始题号偏移（显示真实题号）。
Future<void> showAnswerSheet(
  BuildContext context, {
  required int total,
  required int currentIndex,
  required Set<int> answered,
  Map<int, bool> correctness = const {},
  int baseOffset = 0,
  int? displayTotal,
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
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                Text('已答 ${answered.length} / ${displayTotal ?? total}',
                    style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 14,
              children: [
                _SheetLegend(color: AppColors.success, label: '答对'),
                _SheetLegend(color: AppColors.danger, label: '答错'),
                _SheetLegend(color: AppColors.navy, label: '已答'),
                _SheetLegend(color: Colors.white, label: '未答'),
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
                      child: Text('${baseOffset + i + 1}',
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

class _SheetLegend extends StatelessWidget {
  const _SheetLegend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.divider),
          ),
        ),
        const SizedBox(width: 5),
        Text(label,
            style:
                const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }
}

/// 理论刷题答题页：单选/判断即时判分，多选提交判分；解析展开、收藏、纠错、答题卡跳题。
/// 未登录可本地练习；登录后答题记录同步服务端（自动进错题本）。
///
/// 分页：[loader] 不为空时按页拉取（每页 [pageSize] 题），接近已加载末尾时
/// 自动加载下一页，600+ 题量也不一次拉全部。[baseOffset] 为断点续刷时
/// 首批题目之前的题数，题号/进度按真实位置显示；[resumeKey] 不为空时
/// 本地保存当前题号，下次进入可继续。
class QuizPage extends StatefulWidget {
  const QuizPage({
    super.key,
    required this.title,
    required this.questions,
    this.mode = 'sequential',
    this.initialIndex = 0,
    this.loader,
    this.initialPage = 1,
    this.pageSize = 50,
    this.baseOffset = 0,
    this.totalCount,
    this.resumeKey,
  });
  final String title;
  final List<Question> questions;
  final String mode;
  final int initialIndex;
  final Future<List<Question>> Function(int page)? loader;
  final int initialPage;
  final int pageSize;
  final int baseOffset;
  final int? totalCount;
  final String? resumeKey;

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late int _index;
  late final List<Question> _questions;
  late int _nextPage;
  late bool _hasMore;
  bool _loadingMore = false;
  final Map<int, Set<String>> _chosen = {};
  final Map<int, bool> _judged = {};
  final Map<int, bool> _correct = {};
  final Map<int, bool> _favorited = {};
  final Map<int, bool> _explanationOpen = {};
  bool _recordHintShown = false;

  Question get _question => _questions[_index];
  Set<String> get _currentChosen => _chosen[_index] ?? <String>{};
  bool get _isJudged => _judged[_index] ?? false;
  int get _globalIndex => widget.baseOffset + _index;
  int get _displayTotal =>
      widget.totalCount ?? (widget.baseOffset + _questions.length);

  @override
  void initState() {
    super.initState();
    _questions = List.of(widget.questions);
    _index = _questions.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, _questions.length - 1);
    _nextPage = widget.initialPage + 1;
    _hasMore =
        widget.loader != null && widget.questions.length >= widget.pageSize;
    for (var i = 0; i < _questions.length; i++) {
      final fav = _questions[i].favorited;
      if (fav != null) _favorited[i] = fav;
    }
    _saveProgress();
  }

  void _saveProgress() {
    final key = widget.resumeKey;
    if (key == null || _questions.isEmpty) return;
    // 刷完最后一题（且没有下一页）视为完成，清掉断点。
    if (!_hasMore && _index == _questions.length - 1 && _isJudged) {
      appState.clearQuizProgress(key);
    } else {
      appState.setQuizProgress(key, _globalIndex);
    }
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _loadingMore || widget.loader == null) return;
    setState(() => _loadingMore = true);
    try {
      final more = await widget.loader!(_nextPage);
      if (!mounted) return;
      setState(() {
        final start = _questions.length;
        _questions.addAll(more);
        for (var i = 0; i < more.length; i++) {
          final fav = more[i].favorited;
          if (fav != null) _favorited[start + i] = fav;
        }
        _nextPage++;
        if (more.length < widget.pageSize) _hasMore = false;
      });
    } catch (e) {
      if (mounted) showSnack(context, '加载更多题目失败：${errorMessage(e)}');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _goTo(int index) {
    if (index < 0 || index >= _questions.length) return;
    setState(() => _index = index);
    _saveProgress();
    // 接近已加载末尾时预加载下一页，避免翻页等待。
    if (_questions.length - index <= 10) _loadMore();
  }

  Future<void> _next() async {
    if (_index < _questions.length - 1) {
      _goTo(_index + 1);
    } else if (_hasMore) {
      await _loadMore();
      if (mounted && _index < _questions.length - 1) _goTo(_index + 1);
    } else {
      _openSheet();
    }
  }

  void _openSheet() {
    showAnswerSheet(
      context,
      total: _questions.length,
      currentIndex: _index,
      answered: _judged.keys.toSet(),
      correctness: _correct,
      baseOffset: widget.baseOffset,
      displayTotal: _displayTotal,
      onJump: _goTo,
    );
  }

  bool _isCorrect(Question q, Set<String> chosen) {
    if (q.answer.isEmpty) return false;
    return chosen.length == q.answer.length && chosen.containsAll(q.answer);
  }

  Future<void> _judge() async {
    final q = _question;
    final chosen = _currentChosen;
    if (chosen.isEmpty) return;
    final judgedIndex = _index;
    setState(() {
      _judged[judgedIndex] = true;
      _correct[judgedIndex] = _isCorrect(q, chosen);
      // 答错默认展开解析，答对默认收起（可点开）。
      _explanationOpen[judgedIndex] = !(_correct[judgedIndex] ?? false);
    });
    _saveProgress();
    if (appState.isLoggedIn) {
      try {
        final result = await appState.api.submitAnswer(
          question: q,
          chosen: chosen.toList()..sort(),
          mode: widget.mode,
        );
        if (mounted) {
          setState(() => _correct[judgedIndex] = result.correct);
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

  Future<void> _reportCorrection() async {
    if (!await ensureLogin(context) || !mounted) return;
    final controller = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('题目纠错'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _question.stem,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: '问题描述',
                hintText: '如：答案应为 B / 解析有误 / 选项重复…',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) {
                showSnack(dialogContext, '请先填写问题描述');
                return;
              }
              Navigator.of(dialogContext).pop(text);
            },
            child: const Text('提交纠错'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (content == null || !mounted) return;
    try {
      await appState.api
          .submitCorrection(questionId: _question.id, content: content);
      if (mounted) showSnack(context, '纠错已提交，感谢反馈，我们会核查处理');
    } catch (e) {
      if (mounted) showSnack(context, '提交失败：${errorMessage(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: EmptyView(
          message: '该范围暂无题目，换个入口试试',
          icon: Icons.menu_book_outlined,
          actionLabel: '返回',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }
    final q = _question;
    final options = q.effectiveOptions;
    final correctCount = _correct.values.where((v) => v).length;
    final answeredCount = _judged.length;
    final isLast = _index == _questions.length - 1 && !_hasMore;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: '题目纠错',
            onPressed: _reportCorrection,
          ),
          IconButton(
            icon: Icon(
                (_favorited[_index] ?? false) ? Icons.star : Icons.star_border),
            color: (_favorited[_index] ?? false) ? AppColors.amber : null,
            tooltip: '收藏本题',
            onPressed: _toggleFavorite,
          ),
          IconButton(
            icon: const Icon(Icons.grid_view_outlined),
            tooltip: '答题卡',
            onPressed: _openSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: _displayTotal <= 0
                ? 0
                : ((_globalIndex + 1) / _displayTotal).clamp(0, 1),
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
                      '${_globalIndex + 1} / $_displayTotal · 答对 $correctCount/$answeredCount',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(q.stem,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 1.5)),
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
                if (_loadingMore)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('正在加载更多题目…',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                      ],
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
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => setState(() =>
                                  _explanationOpen[_index] =
                                      !(_explanationOpen[_index] ?? false)),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    const Text('解析',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    const SizedBox(width: 4),
                                    Icon(
                                      (_explanationOpen[_index] ?? false)
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      size: 20,
                                      color: AppColors.textSecondary,
                                    ),
                                    Text(
                                      (_explanationOpen[_index] ?? false)
                                          ? '收起'
                                          : '展开',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_explanationOpen[_index] ?? false)
                              Text(q.explanation,
                                  style: const TextStyle(height: 1.6)),
                          ] else ...[
                            const SizedBox(height: 8),
                            const Text('本题暂无解析',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary)),
                          ],
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _reportCorrection,
                              icon: const Icon(Icons.flag_outlined, size: 16),
                              label: const Text('题目有误？点此纠错'),
                            ),
                          ),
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
                      onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                      child: const Text('上一题'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _loadingMore ? null : _next,
                      child: Text(isLast ? '查看答题卡' : '下一题'),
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
