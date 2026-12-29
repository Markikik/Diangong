import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'video_page.dart';

/// 直播列表 + 详情播放框架。
/// 一期仅列表与播放框架：推流 / 连麦 / 美颜为预留，未接入（页面明示）。
class LivePage extends StatefulWidget {
  const LivePage({super.key});

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  late Future<List<LiveRoom>> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.liveRooms();
  }

  void _retry() => setState(() => _future = appState.api.liveRooms());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('直播课堂')),
      body: AsyncView<List<LiveRoom>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: '暂无直播安排，老师排课后将在这里展示',
        emptyIcon: Icons.live_tv_outlined,
        builder: (rooms) => RefreshIndicator(
          onRefresh: () async => _retry(),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 18, color: AppColors.amberDark),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '一期为直播列表与播放框架，推流、连麦、美颜为预留功能，尚未接入。',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              for (final room in rooms)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => pushPage(context, Routes.liveDetail,
                        LiveDetailPage(roomId: room.id, title: room.title)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CoverImage(
                            url: room.coverUrl,
                            width: 118,
                            height: 74,
                            icon: Icons.live_tv_outlined,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(room.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                Text(
                                  [
                                    if (room.teacher.isNotEmpty)
                                      '主讲：${room.teacher}',
                                    if (room.startAt.isNotEmpty)
                                      formatDateTime(room.startAt),
                                  ].join(' · '),
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary),
                                ),
                                const SizedBox(height: 8),
                                TagChip(
                                  label: room.statusLabel,
                                  color: room.status == 'live'
                                      ? AppColors.danger
                                      : AppColors.navy,
                                ),
                              ],
                            ),
                          ),
                        ],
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

class LiveDetailPage extends StatefulWidget {
  const LiveDetailPage({super.key, required this.roomId, this.title = '直播详情'});
  final int roomId;
  final String title;

  @override
  State<LiveDetailPage> createState() => _LiveDetailPageState();
}

class _LiveDetailPageState extends State<LiveDetailPage> {
  late Future<LiveRoom> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.liveRoom(widget.roomId);
  }

  void _retry() => setState(() => _future = appState.api.liveRoom(widget.roomId));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: '分享直播',
            onPressed: () => SharePlus.instance.share(ShareParams(text: '【电工通】直播课堂：${widget.title}')),
          ),
        ],
      ),
      body: AsyncView<LiveRoom>(
        future: _future,
        onRetry: _retry,
        builder: (room) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            CoverImage(
              url: room.coverUrl,
              height: 190,
              icon: Icons.live_tv_outlined,
              borderRadius: 0,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.title,
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      TagChip(
                        label: room.statusLabel,
                        color: room.status == 'live'
                            ? AppColors.danger
                            : AppColors.navy,
                      ),
                      if (room.teacher.isNotEmpty)
                        TagChip(label: '主讲：${room.teacher}'),
                      if (room.startAt.isNotEmpty)
                        TagChip(label: formatDateTime(room.startAt)),
                    ],
                  ),
                  if (room.intro.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(room.intro, style: const TextStyle(height: 1.6)),
                  ],
                  const SizedBox(height: 20),
                  if (room.playUrl.isNotEmpty &&
                      (room.status == 'live' || room.status == 'ended'))
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow),
                      label: Text(room.status == 'live' ? '进入直播间' : '观看回放'),
                      onPressed: () => pushPage(
                        context,
                        Routes.video,
                        VideoPage(
                          title: room.title,
                          videoUrl: room.playUrl,
                          subtitle:
                              room.teacher.isEmpty ? '' : '主讲：${room.teacher}',
                          note: '播放框架预留：推流、连麦、美颜尚未接入，当前为播放地址直连播放。',
                        ),
                      ),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.navy.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.schedule_outlined,
                                  color: AppColors.navy),
                              SizedBox(width: 8),
                              Text('尚未开播',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w600)),
                            ],
                          ),
                          SizedBox(height: 8),
                          Text(
                            '开播后这里会出现进入直播间按钮。一期为播放框架预留，推流、连麦、美颜尚未接入。',
                            style: TextStyle(
                                fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListenableBuilder(
                      listenable: appState.revision,
                      builder: (context, _) {
                        final reminded =
                            appState.liveReminders.contains(room.id);
                        return OutlinedButton.icon(
                          icon: Icon(reminded
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_none_outlined),
                          label: Text(reminded ? '已设置开播提醒' : '设置开播提醒'),
                          onPressed: () async {
                            await appState.toggleLiveReminder(room.id);
                            if (context.mounted) {
                              showSnack(
                                context,
                                reminded
                                    ? '已取消开播提醒'
                                    : '已设置开播提醒（本地保存）',
                              );
                            }
                          },
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
