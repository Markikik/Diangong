import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'quiz_session.dart';
import 'splash_page.dart';

/// 原生 TTS 通道封装（Android 系统 TextToSpeech，见 MainActivity）。
abstract final class TtsService {
  static const _channel = MethodChannel('diangong/tts');

  /// 朗读文本；失败抛 [PlatformException]，调用方如实提示。
  static Future<void> speak(String text) async {
    await _channel.invokeMethod<bool>('speak', {'text': text});
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (_) {}
  }
}

/// 懒人听题：按顺序拉取当前科目题目，系统 TTS 朗读题干与选项，
/// 可显示答案、朗读解析，上一题/下一题切换。真实题库数据，不做假播放。
class ListenPage extends StatefulWidget {
  const ListenPage({super.key});

  @override
  State<ListenPage> createState() => _ListenPageState();
}

class _ListenPageState extends State<ListenPage> {
  final List<Question> _questions = [];
  int _index = 0;
  int _nextPage = 1;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  bool _showAnswer = false;
  bool _speaking = false;
  String? _error;

  Question? get _question => _questions.isEmpty ? null : _questions[_index];

  @override
  void initState() {
    super.initState();
    _loadFirst();
  }

  @override
  void dispose() {
    TtsService.stop();
    super.dispose();
  }

  Future<void> _loadFirst() async {
    final subjectId = appState.subjectId;
    if (subjectId == null) {
      setState(() {
        _loading = false;
        _error = '请先选择科目';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await appState.api.questions(
        subjectId: subjectId,
        mode: 'sequential',
        page: 1,
        pageSize: quizPageSize,
      );
      if (!mounted) return;
      setState(() {
        _questions
          ..clear()
          ..addAll(list);
        _index = 0;
        _nextPage = 2;
        _hasMore = list.length >= quizPageSize;
        _loading = false;
        _showAnswer = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorMessage(e);
      });
    }
  }

  Future<void> _loadMore() async {
    final subjectId = appState.subjectId;
    if (!_hasMore || _loadingMore || subjectId == null) return;
    setState(() => _loadingMore = true);
    try {
      final more = await appState.api.questions(
        subjectId: subjectId,
        mode: 'sequential',
        page: _nextPage,
        pageSize: quizPageSize,
      );
      if (!mounted) return;
      setState(() {
        _questions.addAll(more);
        _nextPage++;
        if (more.length < quizPageSize) _hasMore = false;
      });
    } catch (e) {
      if (mounted) showSnack(context, '加载更多题目失败：${errorMessage(e)}');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  String _questionSpeech(Question q) {
    final options = q.effectiveOptions;
    final buffer = StringBuffer()
      ..write('第 ${_index + 1} 题，${q.typeLabel}。')
      ..write(q.stem);
    for (var i = 0; i < options.length; i++) {
      buffer.write('。选项 ${String.fromCharCode(65 + i)}，${options[i]}');
    }
    return buffer.toString();
  }

  String _answerSpeech(Question q) {
    final buffer = StringBuffer('正确答案，${q.answer.join('、')}。');
    if (q.explanation.isNotEmpty) {
      buffer.write('解析。${q.explanation}');
    } else {
      buffer.write('本题暂无解析。');
    }
    return buffer.toString();
  }

  Future<void> _speak(String text) async {
    setState(() => _speaking = true);
    try {
      await TtsService.speak(text);
    } on PlatformException catch (e) {
      if (mounted) {
        showSnack(context, e.message ?? '语音朗读不可用，请检查系统文字转语音设置');
      }
    } catch (_) {
      if (mounted) showSnack(context, '语音朗读不可用，请检查系统文字转语音设置');
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _stop() async {
    await TtsService.stop();
    if (mounted) setState(() => _speaking = false);
  }

  Future<void> _goTo(int index) async {
    if (index < 0) return;
    if (index >= _questions.length) {
      if (!_hasMore) {
        showSnack(context, '已经是最后一题');
        return;
      }
      await _loadMore();
      if (!mounted || index >= _questions.length) {
        if (mounted) showSnack(context, '已经是最后一题');
        return;
      }
    }
    await _stop();
    if (!mounted) return;
    setState(() {
      _index = index;
      _showAnswer = false;
    });
    if (_questions.length - index <= 10) _loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    return Scaffold(
      appBar: AppBar(
        title: Text(appState.subjectName.isEmpty
            ? '懒人听题'
            : '懒人听题 · ${appState.subjectName}'),
      ),
      body: _loading
          ? const LoadingView(message: '正在加载题目…')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _loadFirst)
              : q == null
                  ? EmptyView(
                      message: '该科目暂无题目',
                      icon: Icons.headphones_outlined,
                      actionLabel: '切换工种',
                      onAction: () => pushPage(context, Routes.selectSubject,
                          const SelectSubjectPage()),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Row(
                                children: [
                                  TagChip(label: q.typeLabel),
                                  const SizedBox(width: 8),
                                  Text('第 ${_index + 1} 题',
                                      style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12)),
                                  const Spacer(),
                                  const Icon(Icons.headphones_outlined,
                                      size: 18, color: AppColors.navy),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Text(q.stem,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      height: 1.5)),
                              const SizedBox(height: 18),
                              for (var i = 0;
                                  i < q.effectiveOptions.length;
                                  i++)
                                Card(
                                  color: _showAnswer &&
                                          q.answer.contains(
                                              String.fromCharCode(65 + i))
                                      ? AppColors.success
                                          .withValues(alpha: 0.08)
                                      : Colors.white,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      radius: 14,
                                      backgroundColor: _showAnswer &&
                                              q.answer.contains(
                                                  String.fromCharCode(65 + i))
                                          ? AppColors.success
                                          : AppColors.bg,
                                      foregroundColor: _showAnswer &&
                                              q.answer.contains(
                                                  String.fromCharCode(65 + i))
                                          ? Colors.white
                                          : AppColors.navy,
                                      child: Text(String.fromCharCode(65 + i),
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700)),
                                    ),
                                    title: Text(q.effectiveOptions[i]),
                                    trailing: _showAnswer &&
                                            q.answer.contains(
                                                String.fromCharCode(65 + i))
                                        ? const Icon(Icons.check_circle,
                                            color: AppColors.success)
                                        : null,
                                  ),
                                ),
                              if (_showAnswer) ...[
                                const SizedBox(height: 6),
                                Card(
                                  color:
                                      AppColors.amber.withValues(alpha: 0.12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('正确答案：${q.answer.join('、')}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        const SizedBox(height: 8),
                                        Text(
                                          q.explanation.isEmpty
                                              ? '本题暂无解析'
                                              : q.explanation,
                                          style: const TextStyle(height: 1.6),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              if (_loadingMore)
                                const Padding(
                                  padding: EdgeInsets.only(top: 12),
                                  child: Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        icon: Icon(_speaking
                                            ? Icons.volume_up
                                            : Icons.play_arrow),
                                        label: const Text('朗读题目'),
                                        onPressed: () =>
                                            _speak(_questionSpeech(q)),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    OutlinedButton.icon(
                                      icon: const Icon(Icons.stop),
                                      label: const Text('停止'),
                                      onPressed: _stop,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: _index > 0
                                            ? () => _goTo(_index - 1)
                                            : null,
                                        child: const Text('上一题'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () {
                                          setState(
                                              () => _showAnswer = !_showAnswer);
                                          if (_showAnswer) {
                                            _speak(_answerSpeech(q));
                                          }
                                        },
                                        child: Text(
                                            _showAnswer ? '隐藏答案' : '看答案听解析'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: () => _goTo(_index + 1),
                                        child: const Text('下一题'),
                                      ),
                                    ),
                                  ],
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
