import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'quiz_page.dart';

/// 错题本 / 高频错题 / 收藏夹（需登录，入口处已做登录拦截）。
class QuestionListPage extends StatefulWidget {
  const QuestionListPage.wrong({super.key})
      : isWrong = true,
        minWrong = null;
  const QuestionListPage.highFreqWrong({super.key})
      : isWrong = true,
        minWrong = 2;
  const QuestionListPage.favorites({super.key})
      : isWrong = false,
        minWrong = null;
  final bool isWrong;

  /// 不为空时只显示错过至少该次数的题（高频错题重练）。
  final int? minWrong;

  @override
  State<QuestionListPage> createState() => _QuestionListPageState();
}

class _QuestionListPageState extends State<QuestionListPage> {
  late Future<List<Question>> _future;

  String get _title =>
      widget.minWrong != null ? '高频错题' : (widget.isWrong ? '错题本' : '收藏夹');

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Question>> _load() => widget.isWrong
      ? appState.api.wrongQuestions(minWrong: widget.minWrong)
      : appState.api.favoriteQuestions();

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: AsyncView<List<Question>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: widget.minWrong != null
            ? '暂无高频错题（错 ${widget.minWrong} 次以上），说明薄弱点不多，继续保持！'
            : widget.isWrong
                ? '暂无错题，继续保持！答错的题会自动收进这里'
                : '暂无收藏，刷题时点星标即可收藏',
        emptyIcon: widget.isWrong ? Icons.error_outline : Icons.star_border,
        builder: (questions) => RefreshIndicator(
          onRefresh: () async => _retry(),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: Text('开始重练（${questions.length} 题）'),
                  onPressed: () => pushPage(
                    context,
                    Routes.quiz,
                    QuizPage(
                      title: '$_title重练',
                      questions: questions,
                      mode: widget.isWrong ? 'wrong' : 'favorite',
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < questions.length; i++)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: ListTile(
                    title: Text(questions[i].stem,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          TagChip(label: questions[i].typeLabel),
                          if (widget.isWrong && questions[i].wrongCount > 0)
                            TagChip(
                              label: '错 ${questions[i].wrongCount} 次',
                              color: AppColors.danger,
                            ),
                        ],
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => pushPage(
                      context,
                      Routes.quiz,
                      QuizPage(
                        title: _title,
                        questions: questions,
                        mode: widget.isWrong ? 'wrong' : 'favorite',
                        initialIndex: i,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
