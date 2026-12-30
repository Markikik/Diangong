import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'exam_page.dart';
import 'login_page.dart';
import 'question_list_page.dart';

/// 学习辅助：考试倒计时 + 学习方法文章入口 + 我的学习数据快捷入口。
class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学习辅助')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const CountdownCard(),
          const SectionHeader(title: '学习工具'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined,
                      color: AppColors.navy),
                  title: const Text('学习方法文章'),
                  subtitle: const Text('备考规划、刷题方法、实操要点'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      pushPage(context, Routes.articles, const ArticlesPage()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.event_outlined, color: AppColors.navy),
                  title: const Text('考试倒计时'),
                  subtitle: const Text('设置考试日期，每日心中有数'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => pushPage(
                      context, Routes.countdown, const CountdownPage()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.error_outline, color: AppColors.navy),
                  title: const Text('我的错题'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (await ensureLogin(context) && context.mounted) {
                      pushPage(context, Routes.wrongBook,
                          const QuestionListPage.wrong());
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.star_border, color: AppColors.navy),
                  title: const Text('我的收藏'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (await ensureLogin(context) && context.mounted) {
                      pushPage(context, Routes.favorites,
                          const QuestionListPage.favorites());
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.assignment_outlined,
                      color: AppColors.navy),
                  title: const Text('模考成绩记录'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (await ensureLogin(context) && context.mounted) {
                      pushPage(
                          context, Routes.examRecords, const ExamRecordsPage());
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 倒计时卡片（首页/学习辅助共用），本地持久化。
class CountdownCard extends StatelessWidget {
  const CountdownCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState.revision,
      builder: (context, _) {
        final date = appState.examDate;
        final days = date == null
            ? null
            : DateTime(date.year, date.month, date.day)
                .difference(DateTime.now().copyWith(
                    hour: 0,
                    minute: 0,
                    second: 0,
                    millisecond: 0,
                    microsecond: 0))
                .inDays;
        return Container(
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
              const Icon(Icons.timer_outlined,
                  color: AppColors.amber, size: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      date == null
                          ? '设置考试日期'
                          : days! < 0
                              ? '考试日期已过，重新设置'
                              : '距离考试还有 $days 天',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date == null
                          ? '设定目标日期，刷题更有节奏'
                          : '${appState.subjectName} · ${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: () =>
                    pushPage(context, Routes.countdown, const CountdownPage()),
                child: Text(date == null ? '去设置' : '调整'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class CountdownPage extends StatelessWidget {
  const CountdownPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('考试倒计时')),
      body: ListenableBuilder(
        listenable: appState.revision,
        builder: (context, _) {
          final date = appState.examDate;
          final days = date == null
              ? null
              : DateTime(date.year, date.month, date.day)
                  .difference(DateTime.now().copyWith(
                      hour: 0,
                      minute: 0,
                      second: 0,
                      millisecond: 0,
                      microsecond: 0))
                  .inDays;
          final suggestion = switch (days) {
            null => '先设定考试日期，再按剩余天数安排刷题节奏。',
            < 0 => '考试日期已过，如有补考请重新设置日期。',
            0 => '就是今天！带齐证件，提前到场，沉着答题。',
            <= 7 => '冲刺期：以模拟考试和错题本为主，每天一套模考。',
            <= 30 => '强化期：章节刷题查漏补缺，错题隔天重做。',
            _ => '基础期：按章节顺序刷题，配合实操接线理解原理。',
          };
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    days == null ? '--' : '$days',
                    style: const TextStyle(
                      fontSize: 84,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                const Center(
                  child: Text('天后考试',
                      style: TextStyle(color: AppColors.textSecondary)),
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.lightbulb_outline,
                            color: AppColors.amberDark),
                        const SizedBox(width: 10),
                        Expanded(child: Text(suggestion)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(date == null ? '选择考试日期' : '修改考试日期'),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date != null && date.isAfter(now)
                          ? date
                          : now.add(const Duration(days: 30)),
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 730)),
                    );
                    if (picked != null) {
                      await appState.setExamDate(picked);
                      if (context.mounted) showSnack(context, '考试日期已保存');
                    }
                  },
                ),
                if (date != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () async {
                      await appState.setExamDate(null);
                      if (context.mounted) showSnack(context, '已清除考试日期');
                    },
                    child: const Text('清除日期'),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 学习方法文章列表（按分类本地过滤）。
class ArticlesPage extends StatefulWidget {
  const ArticlesPage({super.key, this.initialCategory = ''});
  final String initialCategory;

  @override
  State<ArticlesPage> createState() => _ArticlesPageState();
}

class _ArticlesPageState extends State<ArticlesPage> {
  late Future<List<Article>> _future;
  String _category = '';

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _future = appState.api.articles();
  }

  void _retry() => setState(() => _future = appState.api.articles());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学习方法')),
      body: AsyncView<List<Article>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: '暂无文章，服务器添加后将在这里展示',
        emptyIcon: Icons.article_outlined,
        builder: (articles) {
          final categories = <String>{
            '',
            ...articles.map((a) => a.category).where((c) => c.isNotEmpty),
          }.toList();
          final filtered = _category.isEmpty
              ? articles
              : articles.where((a) => a.category == _category).toList();
          return Column(
            children: [
              if (categories.length > 1)
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    children: [
                      for (final c in categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c.isEmpty ? '全部' : c),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: filtered.isEmpty
                    ? const EmptyView(message: '该分类下暂无文章')
                    : RefreshIndicator(
                        onRefresh: () async => _retry(),
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final a = filtered[i];
                            return Card(
                              child: ListTile(
                                leading: const Icon(Icons.article_outlined,
                                    color: AppColors.navy),
                                title: Text(a.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: a.category.isEmpty
                                    ? null
                                    : Text(a.category),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => pushPage(
                                    context,
                                    Routes.articleDetail,
                                    ArticleDetailPage(
                                        articleId: a.id, title: a.title)),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 文章详情：content_html 走本地 WebView 渲染（H5 混合）。
class ArticleDetailPage extends StatefulWidget {
  const ArticleDetailPage(
      {super.key, required this.articleId, this.title = '文章'});
  final int articleId;
  final String title;

  @override
  State<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends State<ArticleDetailPage> {
  late Future<Article> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.article(widget.articleId);
  }

  void _retry() =>
      setState(() => _future = appState.api.article(widget.articleId));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: '分享',
            onPressed: () async {
              final article = await _future.catchError(
                  (_) => Article(id: widget.articleId, title: widget.title));
              await SharePlus.instance
                  .share(ShareParams(text: '【电工通】${article.title}'));
            },
          ),
        ],
      ),
      body: AsyncView<Article>(
        future: _future,
        onRetry: _retry,
        builder: (article) {
          if (article.contentHtml.trim().isEmpty) {
            return const EmptyView(message: '文章内容为空');
          }
          return HtmlContentView(
              html: article.contentHtml, title: article.title);
        },
      ),
    );
  }
}

/// 本地 HTML 渲染容器（自创排版样式）。
class HtmlContentView extends StatefulWidget {
  const HtmlContentView({super.key, required this.html, this.title = ''});
  final String html;
  final String title;

  @override
  State<HtmlContentView> createState() => _HtmlContentViewState();
}

class _HtmlContentViewState extends State<HtmlContentView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    final isHtml = widget.html.contains('<');
    final body = isHtml
        ? widget.html
        : widget.html
            .split('\n')
            .where((line) => line.trim().isNotEmpty)
            .map((line) => '<p>$line</p>')
            .join();
    final doc = '''
<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
body{font-family:sans-serif;margin:0;padding:20px;color:#1A2733;line-height:1.8;font-size:16px;background:#fff}
h1{font-size:22px;color:#0B2A4A}h2{font-size:18px;color:#0B2A4A}
img{max-width:100%;height:auto;border-radius:8px}
a{color:#14406E}
</style></head><body>
${widget.title.isEmpty ? '' : '<h1>${widget.title}</h1>'}
$body
</body></html>''';
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..loadHtmlString(doc);
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

/// H5 混合页容器：打开外部链接（banner/shortcut link_type=url）。
class H5Page extends StatefulWidget {
  const H5Page({super.key, required this.url, this.title = '详情'});
  final String url;
  final String title;

  @override
  State<H5Page> createState() => _H5PageState();
}

class _H5PageState extends State<H5Page> {
  late final WebViewController _controller;
  int _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onWebResourceError: (e) {
            if (mounted && e.isForMainFrame == true) {
              setState(() => _error = '页面加载失败：${e.description}');
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: () {
              setState(() => _error = null);
              _controller.reload();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_progress < 100)
            LinearProgressIndicator(
              value: _progress == 0 ? null : _progress / 100,
              color: AppColors.amber,
              backgroundColor: AppColors.divider,
            ),
          Expanded(
            child: _error != null
                ? ErrorView(
                    message: _error!,
                    onRetry: () {
                      setState(() => _error = null);
                      _controller.reload();
                    },
                  )
                : WebViewWidget(controller: _controller),
          ),
        ],
      ),
    );
  }
}
