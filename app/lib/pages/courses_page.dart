import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'video_page.dart';

/// 视频课程列表（课程 Tab / 首页入口共用；embedded 时不带 AppBar）。
class CoursesPage extends StatefulWidget {
  const CoursesPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  late Future<List<Course>> _future;
  late Future<List<Subject>> _subjectsFuture;
  int? _subjectId;

  @override
  void initState() {
    super.initState();
    _subjectId = appState.subjectId;
    _future = appState.api.courses(subjectId: _subjectId);
    _subjectsFuture = appState.api.subjects().catchError((_) => <Subject>[]);
  }

  void _reload() =>
      setState(() => _future = appState.api.courses(subjectId: _subjectId));

  @override
  Widget build(BuildContext context) {
    final body = Column(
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
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('全部'),
                      selected: _subjectId == null,
                      onSelected: (_) {
                        setState(() => _subjectId = null);
                        _reload();
                      },
                    ),
                  ),
                  for (final s in subjects)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s.name),
                        selected: _subjectId == s.id,
                        onSelected: (_) {
                          setState(() => _subjectId = s.id);
                          _reload();
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        Expanded(
          child: AsyncView<List<Course>>(
            future: _future,
            onRetry: _reload,
            isEmpty: (list) => list.isEmpty,
            emptyMessage: '该科目暂无课程，换个科目看看',
            emptyIcon: Icons.play_circle_outline,
            builder: (courses) => RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: courses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) => CourseCard(course: courses[i]),
              ),
            ),
          ),
        ),
      ],
    );
    return Scaffold(appBar: AppBar(title: const Text('视频课程')), body: body);
  }
}

class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.course});
  final Course course;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => pushPage(
          context,
          Routes.courseDetail,
          CourseDetailPage(courseId: course.id, title: course.title),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CoverImage(
                url: course.coverUrl,
                width: 118,
                height: 74,
                icon: Icons.play_circle_outline,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    if (course.intro.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(course.intro,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                    ],
                    const SizedBox(height: 8),
                    TagChip(
                      label: course.accessLevel == 'vip' ? 'VIP 课程 · 本期免费' : '免费课程',
                      color: course.accessLevel == 'vip'
                          ? AppColors.amberDark
                          : AppColors.success,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 课程详情：简介 + 目录（课时），点课时进播放页。
class CourseDetailPage extends StatefulWidget {
  const CourseDetailPage({super.key, required this.courseId, this.title = '课程详情'});
  final int courseId;
  final String title;

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  late Future<Course> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.course(widget.courseId);
  }

  void _retry() => setState(() => _future = appState.api.course(widget.courseId));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: '分享课程',
            onPressed: () async {
              final course = await _future.catchError(
                  (_) => Course(id: widget.courseId, title: widget.title));
              await SharePlus.instance.share(ShareParams(text: '【电工通】免费课程：${course.title}'));
            },
          ),
        ],
      ),
      body: AsyncView<Course>(
        future: _future,
        onRetry: _retry,
        builder: (course) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            CoverImage(
              url: course.coverUrl,
              height: 190,
              icon: Icons.play_circle_outline,
              borderRadius: 0,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(course.title,
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  TagChip(
                    label: course.accessLevel == 'vip' ? 'VIP 课程 · 本期免费开放' : '免费课程',
                    color: course.accessLevel == 'vip'
                        ? AppColors.amberDark
                        : AppColors.success,
                  ),
                  if (course.intro.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(course.intro,
                        style: const TextStyle(
                            height: 1.6, color: AppColors.textPrimary)),
                  ],
                ],
              ),
            ),
            SectionHeader(title: '课程目录（${course.lessons.length} 节）'),
            if (course.lessons.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: EmptyView(
                  message: '暂无课时，老师录制后将在这里更新',
                  icon: Icons.video_library_outlined,
                ),
              )
            else
              for (var i = 0; i < course.lessons.length; i++)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.navy,
                      foregroundColor: AppColors.amber,
                      child: Text('${i + 1}'),
                    ),
                    title: Text(course.lessons[i].title),
                    subtitle: course.lessons[i].durationSec > 0
                        ? Text(formatDuration(course.lessons[i].durationSec))
                        : null,
                    trailing: const Icon(Icons.play_circle_fill,
                        color: AppColors.amberDark, size: 30),
                    onTap: () {
                      final lesson = course.lessons[i];
                      if (lesson.videoUrl.isEmpty) {
                        showSnack(context, '该课时暂无视频源');
                        return;
                      }
                      pushPage(
                        context,
                        Routes.video,
                        VideoPage(
                          title: lesson.title,
                          videoUrl: lesson.videoUrl,
                          subtitle: course.title,
                        ),
                      );
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
