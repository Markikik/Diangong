import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_page.dart';
import 'question_list_page.dart';
import 'quiz_page.dart';
import 'splash_page.dart';

/// 模拟考试口径：组卷 100 题（题量不足按现有题量并明示），
/// 判断约 40 / 单选约 60（题库配比不足时按现有配比组卷），80 分及格。
const examQuestionTarget = 100;
const examPassScore = 80;

String scoreTextOf(double score) => score == score.roundToDouble()
    ? '${score.toInt()}'
    : score.toStringAsFixed(1);

/// 最近 3 次模考趋势卡（真实记录）：连续达标（≥80）给出提示。
class ExamTrendCard extends StatelessWidget {
  const ExamTrendCard({super.key, required this.records});
  final List<ExamRecord> records;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return const Card(
        margin: EdgeInsets.fromLTRB(16, 0, 16, 0),
        child: ListTile(
          leading: Icon(Icons.show_chart_outlined, color: AppColors.navy),
          title: Text('暂无模考记录'),
          subtitle: Text('完成一次模拟考试后，这里会显示最近 3 次成绩趋势'),
        ),
      );
    }
    final recent = records.take(3).toList();
    final allPassed =
        recent.length == 3 && recent.every((r) => r.score >= examPassScore);
    final latestPassed = recent.first.score >= examPassScore;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.show_chart_outlined,
                    color: AppColors.navy, size: 20),
                SizedBox(width: 8),
                Text('最近模考趋势', style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (var i = recent.length - 1; i >= 0; i--) ...[
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${scoreTextOf(recent[i].score)} 分',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: recent[i].score >= examPassScore
                                ? AppColors.success
                                : AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: (recent[i].score / 100).clamp(0, 1),
                          minHeight: 7,
                          color: recent[i].score >= examPassScore
                              ? AppColors.success
                              : AppColors.amberDark,
                          backgroundColor: AppColors.divider,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          i == 0 ? '最近一次' : '倒数第 ${i + 1} 次',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (i > 0) const SizedBox(width: 14),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              allPassed
                  ? '连续 3 次模考均达 80 分以上，状态稳定，可以准备上考场了。'
                  : latestPassed
                      ? '最近一次已达 80 分及格线，再连续达标几次更稳妥。'
                      : '最近一次未达 80 分，先去错题本复盘，再来一套模考。',
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// 模拟考试须知：登录后组卷（试卷不带答案，交卷服务端判分）。
class ExamIntroPage extends StatefulWidget {
  const ExamIntroPage({super.key});

  @override
  State<ExamIntroPage> createState() => _ExamIntroPageState();
}

class _ExamIntroPageState extends State<ExamIntroPage> {
  bool _starting = false;
  Future<List<ExamRecord>>? _recordsFuture;

  @override
  void initState() {
    super.initState();
    _recordsFuture = _loadRecords();
  }

  Future<List<ExamRecord>>? _loadRecords() {
    if (!appState.isLoggedIn) return null;
    return appState.api.examRecords().catchError((_) => <ExamRecord>[]);
  }

  void _reloadRecords() => setState(() => _recordsFuture = _loadRecords());

  Future<void> _start() async {
    if (appState.subjectId == null) {
      showSnack(context, '请先选择科目');
      await pushPage(context, Routes.selectSubject, const SelectSubjectPage());
      return;
    }
    if (!await ensureLogin(context) || !mounted) return;
    setState(() => _starting = true);
    try {
      final paper = await appState.api.examPaper(appState.subjectId!);
      if (!mounted) return;
      if (paper.questions.isEmpty) {
        showSnack(context, '题库暂无足够题目组卷，请稍后再试');
        return;
      }
      // 组卷口径明示：题量/配比与目标不一致时如实告知，不假装 100 题。
      final judgeCount = paper.questions.where((q) => q.type == 'judge').length;
      final singleCount =
          paper.questions.where((q) => q.type == 'single').length;
      final multiCount = paper.questions.length - judgeCount - singleCount;
      if (paper.questions.length != examQuestionTarget) {
        showSnack(
            context, '本卷共 ${paper.questions.length} 题（题库题量不足 100 题，按现有题量组卷）');
      }
      await pushPage(
        context,
        Routes.exam,
        ExamPage(
          paper: paper,
          subjectName: appState.subjectName,
          judgeCount: judgeCount,
          singleCount: singleCount,
          multiCount: multiCount,
        ),
      );
      if (mounted) _reloadRecords();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('模拟考试')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.timer_outlined,
                    color: AppColors.amber, size: 36),
                const SizedBox(height: 12),
                Text(
                  appState.subjectName.isEmpty
                      ? '模拟考试'
                      : '${appState.subjectName}模拟考试',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const Text('100 题组卷 · 判断约 40 / 单选约 60 · 80 分及格',
                    style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          const SectionHeader(title: '考试须知'),
          const Card(
            margin: EdgeInsets.symmetric(horizontal: 16),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _NoticeLine(
                      '组卷 100 题：判断约 40 题、单选约 60 题；题库题量或配比不足时按现有题量组卷并在开考时明示。'),
                  _NoticeLine('各科目默认满分 100 分、80 分及格；试卷不带答案，交卷后服务端统一判分。'),
                  _NoticeLine('限时作答，答题页顶部显示剩余时间，时间到自动交卷。'),
                  _NoticeLine('单选/判断点选即答；多选可多选，选完点下一题。'),
                  _NoticeLine('点右上角答题卡可查看进度并跳题，未答题也可交卷（按错计）。'),
                  _NoticeLine('答错的题会自动进入错题本，交卷后可去错题本重练。'),
                  _NoticeLine('模拟考试需登录，成绩保存在你的账号下并计入排行榜。'),
                ],
              ),
            ),
          ),
          const SectionHeader(title: '连续模考趋势'),
          if (_recordsFuture == null)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: ListTile(
                leading: const Icon(Icons.show_chart_outlined,
                    color: AppColors.navy),
                title: const Text('登录后查看最近 3 次模考趋势'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  if (await ensureLogin(context) && context.mounted) {
                    _reloadRecords();
                  }
                },
              ),
            )
          else
            FutureBuilder<List<ExamRecord>>(
              future: _recordsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(height: 110, child: LoadingView());
                }
                return ExamTrendCard(records: snapshot.data ?? const []);
              },
            ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: Text(_starting ? '正在组卷…' : '开始考试'),
              onPressed: _starting ? null : _start,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.assignment_outlined),
                    label: const Text('成绩记录'),
                    onPressed: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.examRecords,
                            const ExamRecordsPage());
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: const Text('排行榜'),
                    onPressed: () =>
                        pushPage(context, Routes.ranking, const RankingPage()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeLine extends StatelessWidget {
  const _NoticeLine(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline,
              size: 18, color: AppColors.amberDark),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(height: 1.5))),
        ],
      ),
    );
  }
}

/// 计时答题页。
class ExamPage extends StatefulWidget {
  const ExamPage({
    super.key,
    required this.paper,
    this.subjectName = '',
    this.judgeCount = 0,
    this.singleCount = 0,
    this.multiCount = 0,
  });
  final ExamPaper paper;
  final String subjectName;
  final int judgeCount;
  final int singleCount;
  final int multiCount;

  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  int _index = 0;
  final Map<int, Set<String>> _answers = {}; // index -> letters
  late int _remainSec;
  Timer? _timer;
  bool _submitting = false;
  DateTime? _startedAt;

  Question get _question => widget.paper.questions[_index];
  Set<String> get _current => _answers[_index] ?? <String>{};

  @override
  void initState() {
    super.initState();
    _remainSec = widget.paper.durationSec > 0 ? widget.paper.durationSec : 3600;
    _startedAt = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _remainSec--);
      if (_remainSec <= 0) {
        _timer?.cancel();
        _submit(auto: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _timeText {
    final sec = _remainSec < 0 ? 0 : _remainSec;
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  void _tapOption(String letter) {
    setState(() {
      final set = _answers.putIfAbsent(_index, () => <String>{});
      if (_question.isMulti) {
        if (!set.remove(letter)) set.add(letter);
        if (set.isEmpty) _answers.remove(_index);
      } else {
        set
          ..clear()
          ..add(letter);
      }
    });
  }

  Future<void> _confirmSubmit() async {
    final unanswered = widget.paper.questions.length - _answers.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认交卷'),
        content: Text(unanswered > 0
            ? '还有 $unanswered 题未作答，未答按错计。确认交卷吗？'
            : '全部题目已作答，确认交卷吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('再检查一下'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认交卷'),
          ),
        ],
      ),
    );
    if (ok == true) await _submit();
  }

  Future<void> _submit({bool auto = false}) async {
    if (_submitting) return;
    _timer?.cancel();
    setState(() => _submitting = true);
    final durationSec = _startedAt == null
        ? 0
        : DateTime.now().difference(_startedAt!).inSeconds;
    try {
      final answers = <int, List<String>>{};
      _answers.forEach((index, letters) {
        answers[widget.paper.questions[index].id] = letters.toList()..sort();
      });
      final result = await appState.api.submitExam(
        paperId: widget.paper.paperId,
        answers: answers,
        durationSec: durationSec,
      );
      if (!mounted) return;
      if (auto) showSnack(context, '时间到，已自动交卷');
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: Routes.examResult),
          builder: (_) => ExamResultPage(
            result: result,
            paper: widget.paper,
            answers: answers,
            durationSec: durationSec,
            subjectName: widget.subjectName,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showSnack(context, '交卷失败：${errorMessage(e)}，请重试');
      setState(() => _submitting = false);
      // 交卷失败恢复计时（剩余时间大于 0 时）
      if (_remainSec > 0) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted) return;
          setState(() => _remainSec--);
          if (_remainSec <= 0) {
            _timer?.cancel();
            _submit(auto: true);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final options = q.effectiveOptions;
    final urgent = _remainSec <= 300;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _submitting) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('退出考试'),
            content: const Text('退出后本次答题不会保存，确认退出吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('继续答题'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('确认退出'),
              ),
            ],
          ),
        );
        if (ok == true && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '剩余 $_timeText',
            style: TextStyle(color: urgent ? AppColors.amber : Colors.white),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.grid_view_outlined),
              tooltip: '答题卡',
              onPressed: () => showAnswerSheet(
                context,
                total: widget.paper.questions.length,
                currentIndex: _index,
                answered: _answers.keys.toSet(),
                onJump: (i) => setState(() => _index = i),
              ),
            ),
            TextButton(
              onPressed: _submitting ? null : _confirmSubmit,
              child: const Text('交卷', style: TextStyle(color: AppColors.amber)),
            ),
          ],
        ),
        body: Column(
          children: [
            LinearProgressIndicator(
              value: widget.paper.questions.isEmpty
                  ? 0
                  : _answers.length / widget.paper.questions.length,
              color: AppColors.amber,
              backgroundColor: AppColors.divider,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                '共 ${widget.paper.questions.length} 题'
                '${widget.judgeCount > 0 ? ' · 判断 ${widget.judgeCount}' : ''}'
                '${widget.singleCount > 0 ? ' · 单选 ${widget.singleCount}' : ''}'
                '${widget.multiCount > 0 ? ' · 多选 ${widget.multiCount}' : ''}'
                ' · $examPassScore 分及格',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      TagChip(label: q.typeLabel),
                      const Spacer(),
                      Text(
                        '${_index + 1} / ${widget.paper.questions.length} · 已答 ${_answers.length}',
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
                      selected: _current.contains(String.fromCharCode(65 + i)),
                      onTap: () => _tapOption(String.fromCharCode(65 + i)),
                    ),
                  if (q.isMulti)
                    const Text('多选题：可选择多个选项',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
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
                        onPressed:
                            _index > 0 ? () => setState(() => _index--) : null,
                        child: const Text('上一题'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _index < widget.paper.questions.length - 1
                            ? () => setState(() => _index++)
                            : (_submitting ? null : _confirmSubmit),
                        child: Text(_index < widget.paper.questions.length - 1
                            ? '下一题'
                            : '交卷'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 成绩页：分数/是否通过（80 分及格）/答对数/用时 + 最近趋势 + 逐题回顾 + 分享。
class ExamResultPage extends StatefulWidget {
  const ExamResultPage({
    super.key,
    required this.result,
    required this.paper,
    required this.answers,
    required this.durationSec,
    this.subjectName = '',
  });
  final ExamResult result;
  final ExamPaper paper;
  final Map<int, List<String>> answers;
  final int durationSec;
  final String subjectName;

  @override
  State<ExamResultPage> createState() => _ExamResultPageState();
}

class _ExamResultPageState extends State<ExamResultPage> {
  Future<List<ExamRecord>>? _recordsFuture;

  ExamResult get result => widget.result;
  ExamPaper get paper => widget.paper;
  Map<int, List<String>> get answers => widget.answers;
  int get durationSec => widget.durationSec;
  String get subjectName => widget.subjectName;
  bool get passed => result.score >= examPassScore;

  @override
  void initState() {
    super.initState();
    if (appState.isLoggedIn) {
      _recordsFuture =
          appState.api.examRecords().catchError((_) => <ExamRecord>[]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scoreText = scoreTextOf(result.score);
    // detail 逐题信息按 question_id 索引（字段容错）
    final detailById = <int, Map<String, dynamic>>{};
    for (final d in result.detail) {
      final qid = asInt(d['question_id'] ?? d['id']);
      if (qid != 0) detailById[qid] = d;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('考试成绩')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: passed
                    ? const [AppColors.navy, AppColors.navyLight]
                    : const [Color(0xFF6D4C00), AppColors.amberDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Icon(
                  passed ? Icons.emoji_events_outlined : Icons.refresh_outlined,
                  color: AppColors.amber,
                  size: 44,
                ),
                const SizedBox(height: 10),
                Text('$scoreText 分',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  passed ? '恭喜通过模拟考试（80 分及格）！' : '未达到 80 分及格线，看看错题再战',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _stat('答对', '${result.correctCount}'),
                    _stat('总题数', '${result.total}'),
                    _stat('及格线', '$examPassScore'),
                    _stat(
                        '用时',
                        formatDuration(durationSec).isEmpty
                            ? '不足1分钟'
                            : formatDuration(durationSec)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('分享成绩'),
                  onPressed: () => SharePlus.instance.share(ShareParams(
                    text:
                        '【电工通】我在${subjectName.isEmpty ? '' : subjectName}模拟考试中得了 $scoreText 分，答对 ${result.correctCount}/${result.total} 题！',
                  )),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.assignment_outlined),
                  label: const Text('成绩记录'),
                  onPressed: () => pushPage(
                      context, Routes.examRecords, const ExamRecordsPage()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.emoji_events_outlined),
            label: const Text('查看排行榜'),
            onPressed: () =>
                pushPage(context, Routes.ranking, const RankingPage()),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.error_outline),
                  label: const Text('去错题本重练'),
                  onPressed: () => pushPage(context, Routes.wrongBook,
                      const QuestionListPage.wrong()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.refresh_outlined),
                  label: const Text('再来一套'),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: Routes.examIntro),
                      builder: (_) => const ExamIntroPage(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('本次答错的题已自动进入错题本，可在错题本中重练。',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          if (_recordsFuture != null) ...[
            const SectionHeader(title: '连续模考趋势'),
            FutureBuilder<List<ExamRecord>>(
              future: _recordsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(height: 110, child: LoadingView());
                }
                return ExamTrendCard(records: snapshot.data ?? const []);
              },
            ),
          ],
          if (detailById.isNotEmpty) ...[
            const SectionHeader(title: '逐题回顾'),
            for (var i = 0; i < paper.questions.length; i++)
              _reviewCard(
                  i, paper.questions[i], detailById[paper.questions[i].id]),
          ],
          const SizedBox(height: 20),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('返回'),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Widget _reviewCard(int index, Question q, Map<String, dynamic>? detail) {
    if (detail == null) return const SizedBox.shrink();
    final correct = asBool(detail['correct']);
    final answer = parseAnswer(
        detail['answer'] ?? detail['answer_json'], q.effectiveOptions);
    final chosen = answers[q.id] ?? const <String>[];
    final explanation = asStr(detail['explanation']);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(correct ? Icons.check_circle : Icons.cancel,
                    size: 18,
                    color: correct ? AppColors.success : AppColors.danger),
                const SizedBox(width: 8),
                Text('第 ${index + 1} 题 · ${q.typeLabel}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 8),
            Text(q.stem, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 8),
            Text(
              '你的答案：${chosen.isEmpty ? '未作答' : chosen.join('、')}'
              '${answer.isEmpty ? '' : ' · 正确答案：${answer.join('、')}'}',
              style:
                  const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            if (explanation.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('解析：$explanation',
                  style: const TextStyle(fontSize: 13, height: 1.5)),
            ],
          ],
        ),
      ),
    );
  }
}

/// 成绩记录（需登录）。
class ExamRecordsPage extends StatefulWidget {
  const ExamRecordsPage({super.key});

  @override
  State<ExamRecordsPage> createState() => _ExamRecordsPageState();
}

class _ExamRecordsPageState extends State<ExamRecordsPage> {
  late Future<List<ExamRecord>> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.examRecords();
  }

  void _retry() => setState(() => _future = appState.api.examRecords());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('成绩记录')),
      body: AsyncView<List<ExamRecord>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: '暂无模考记录，完成一次模拟考试后将在这里展示',
        emptyIcon: Icons.assignment_outlined,
        builder: (records) => RefreshIndicator(
          onRefresh: () async => _retry(),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SectionHeader(title: '连续模考趋势'),
              ExamTrendCard(records: records),
              const SectionHeader(title: '全部记录'),
              for (final r in records)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: r.score >= examPassScore
                          ? AppColors.success
                          : AppColors.navy,
                      foregroundColor: Colors.white,
                      child: Text(scoreTextOf(r.score),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                              '得分 ${scoreTextOf(r.score)} · 答对 ${r.correctCount}/${r.total}'),
                        ),
                        TagChip(
                          label: r.score >= examPassScore ? '达标' : '未达标',
                          color: r.score >= examPassScore
                              ? AppColors.success
                              : AppColors.danger,
                        ),
                      ],
                    ),
                    subtitle: Text([
                      if (r.createdAt.isNotEmpty) formatDateTime(r.createdAt),
                      if (r.durationSec > 0)
                        '用时 ${formatDuration(r.durationSec)}',
                    ].join(' · ')),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 排行榜（脱敏昵称 + 分数，按当前科目）。
class RankingPage extends StatefulWidget {
  const RankingPage({super.key});

  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  late Future<List<RankingEntry>> _future;
  late Future<List<Subject>> _subjectsFuture;
  int? _subjectId;

  @override
  void initState() {
    super.initState();
    _subjectId = appState.subjectId;
    _future = _load();
    _subjectsFuture = appState.api.subjects().catchError((_) => <Subject>[]);
  }

  Future<List<RankingEntry>> _load() {
    final id = _subjectId;
    if (id == null) return Future.value(const <RankingEntry>[]);
    return appState.api.ranking(id);
  }

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('排行榜')),
      body: Column(
        children: [
          FutureBuilder<List<Subject>>(
            future: _subjectsFuture,
            builder: (context, snapshot) {
              final subjects = snapshot.data ?? const <Subject>[];
              if (subjects.isEmpty) return const SizedBox(height: 8);
              return SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    for (final s in subjects)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s.name),
                          selected: _subjectId == s.id,
                          onSelected: (_) {
                            setState(() => _subjectId = s.id);
                            _retry();
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: AsyncView<List<RankingEntry>>(
              future: _future,
              onRetry: _retry,
              isEmpty: (list) => list.isEmpty,
              emptyMessage:
                  _subjectId == null ? '请先选择科目再查看排行榜' : '暂无排行数据，完成模考即可上榜',
              emptyIcon: Icons.emoji_events_outlined,
              builder: (entries) => RefreshIndicator(
                onRefresh: () async => _retry(),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final e = entries[i];
                    final rank = e.rank > 0 ? e.rank : i + 1;
                    final score = e.score == e.score.roundToDouble()
                        ? '${e.score.toInt()}'
                        : e.score.toStringAsFixed(1);
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              rank <= 3 ? AppColors.amber : AppColors.bg,
                          foregroundColor: AppColors.navy,
                          child: Text('$rank',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        title: Text(e.nickname),
                        trailing: Text('$score 分',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.amberDark)),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
