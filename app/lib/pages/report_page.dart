import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_page.dart';
import 'quiz_session.dart';
import 'splash_page.dart';

String formatScore(double? score) {
  if (score == null) return '--';
  return score == score.roundToDouble()
      ? '${score.toInt()}'
      : score.toStringAsFixed(1);
}

/// 数据报告：stats 真实数据（进度/正确率/错题/收藏/模考），未登录引导登录。
class DataReportPage extends StatefulWidget {
  const DataReportPage({super.key});

  @override
  State<DataReportPage> createState() => _DataReportPageState();
}

class _DataReportPageState extends State<DataReportPage> {
  Future<UserStats>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<UserStats>? _load() {
    final subjectId = appState.subjectId;
    if (!appState.isLoggedIn || subjectId == null) return null;
    return appState.api.stats(subjectId);
  }

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('数据报告')),
      body: ListenableBuilder(
        listenable: appState.revision,
        builder: (context, _) {
          if (!appState.isLoggedIn) {
            return EmptyView(
              message: '登录后查看刷题进度、正确率与模考成绩报告',
              icon: Icons.bar_chart_outlined,
              actionLabel: '去登录',
              onAction: () async {
                if (await ensureLogin(context) && context.mounted) _retry();
              },
            );
          }
          if (appState.subjectId == null) {
            return EmptyView(
              message: '请先选择科目，再查看该科目的数据报告',
              icon: Icons.electrical_services_outlined,
              actionLabel: '选择科目',
              onAction: () async {
                await pushPage(
                    context, Routes.selectSubject, const SelectSubjectPage());
                if (context.mounted) _retry();
              },
            );
          }
          _future ??= _load();
          return AsyncView<UserStats>(
            future: _future!,
            onRetry: _retry,
            builder: (stats) => RefreshIndicator(
              onRefresh: () async => _retry(),
              child: ListView(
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
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 84,
                          height: 84,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CircularProgressIndicator(
                                value: stats.progressRatio,
                                strokeWidth: 8,
                                color: AppColors.amber,
                                backgroundColor: Colors.white24,
                              ),
                              Center(
                                child: Text(
                                  '${(stats.progressRatio * 100).round()}%',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800),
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
                                appState.subjectName.isEmpty
                                    ? '刷题进度'
                                    : '${appState.subjectName}刷题进度',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '已刷 ${stats.answeredQuestions} / ${stats.totalQuestions} 题'
                                ' · 正确率 ${stats.accuracy == null ? '--' : '${stats.accuracy!.round()}%'}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SectionHeader(title: '刷题数据'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.15,
                      children: [
                        _statCard('累计答题', '${stats.answerCount} 次'),
                        _statCard('答对', '${stats.correctCount} 题'),
                        _statCard(
                            '正确率',
                            stats.accuracy == null
                                ? '--'
                                : '${stats.accuracy!.round()}%'),
                        _statCard('错题', '${stats.wrongCount} 题'),
                        _statCard('收藏', '${stats.favoriteCount} 题'),
                        _statCard('题库总量', '${stats.totalQuestions} 题'),
                      ],
                    ),
                  ),
                  const SectionHeader(title: '模拟考试'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.15,
                      children: [
                        _statCard('模考次数', '${stats.examCount} 次'),
                        _statCard('最佳成绩', '${formatScore(stats.bestScore)} 分'),
                        _statCard(
                            '最近成绩', '${formatScore(stats.latestScore)} 分'),
                      ],
                    ),
                  ),
                  if (stats.examCount == 0)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Text('尚未参加模拟考试，完成一次模考后这里会显示成绩。',
                          style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  const SectionHeader(title: '章节进度'),
                  if (stats.chapters.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text('暂无章节进度数据',
                          style: TextStyle(color: AppColors.textSecondary)),
                    )
                  else
                    for (var i = 0; i < stats.chapters.length; i++)
                      ChapterProgressTile(
                        index: i,
                        chapter: stats.chapters[i],
                        loggedIn: true,
                        onTap: () async {
                          final subjectId = appState.subjectId;
                          if (subjectId == null) return;
                          await startQuiz(
                            context,
                            title: stats.chapters[i].name,
                            mode: 'chapter',
                            chapterId: stats.chapters[i].id,
                            resumeKey: chapterResumeKey(
                                subjectId, stats.chapters[i].id),
                            totalCount: stats.chapters[i].questionCount > 0
                                ? stats.chapters[i].questionCount
                                : null,
                          );
                          if (context.mounted) _retry();
                        },
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statCard(String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy)),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}
