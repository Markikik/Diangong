import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_theme.dart';

/// 视频播放页：播放/暂停、进度拖动、倍速、全屏（横屏）、分享。
/// 课程课时与直播回放/播放框架共用。
class VideoPage extends StatefulWidget {
  const VideoPage({
    super.key,
    required this.title,
    required this.videoUrl,
    this.subtitle = '',
    this.note = '',
  });
  final String title;
  final String videoUrl;
  final String subtitle;
  final String note;

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  VideoPlayerController? _controller;
  bool _initializing = true;
  String? _error;
  double _speed = 1.0;
  bool _landscape = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() {
      _initializing = true;
      _error = null;
    });
    final old = _controller;
    _controller = null;
    await old?.dispose();
    final controller =
        VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
    _controller = controller;
    controller.addListener(_onTick);
    try {
      await controller.initialize();
      await controller.setPlaybackSpeed(_speed);
      await controller.play();
      if (mounted) setState(() => _initializing = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _error = '视频加载失败，请检查网络或视频源地址';
        });
      }
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _toggleFullscreen() async {
    _landscape = !_landscape;
    if (_landscape) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (mounted) setState(() {});
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final position = ready ? controller.value.position : Duration.zero;
    final duration = ready ? controller.value.duration : Duration.zero;
    final playing = ready && controller.value.isPlaying;

    final player = Container(
      color: Colors.black,
      child: AspectRatio(
        aspectRatio: ready && controller.value.aspectRatio > 0
            ? controller.value.aspectRatio
            : 16 / 9,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (ready) VideoPlayer(controller),
            if (_initializing)
              const CircularProgressIndicator(color: AppColors.amber),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off_outlined,
                        color: Colors.white70, size: 44),
                    const SizedBox(height: 10),
                    Text(_error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white)),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _init, child: const Text('重试')),
                  ],
                ),
              ),
            if (ready && !playing)
              IconButton(
                iconSize: 64,
                icon: const Icon(Icons.play_circle_fill, color: Colors.white),
                onPressed: () => controller.play(),
              ),
          ],
        ),
      ),
    );

    final controls = Column(
      children: [
        Slider(
          value: duration.inMilliseconds == 0
              ? 0
              : position.inMilliseconds
                  .clamp(0, duration.inMilliseconds)
                  .toDouble(),
          max: duration.inMilliseconds == 0
              ? 1
              : duration.inMilliseconds.toDouble(),
          activeColor: AppColors.amber,
          onChanged: ready
              ? (v) =>
                  controller.seekTo(Duration(milliseconds: v.toInt()))
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                tooltip: playing ? '暂停' : '播放',
                onPressed: ready
                    ? () => playing ? controller.pause() : controller.play()
                    : null,
              ),
              Text('${_fmt(position)} / ${_fmt(duration)}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
              const Spacer(),
              PopupMenuButton<double>(
                tooltip: '倍速',
                initialValue: _speed,
                onSelected: (v) async {
                  setState(() => _speed = v);
                  await controller?.setPlaybackSpeed(v);
                },
                itemBuilder: (_) => [
                  for (final s in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                    PopupMenuItem(value: s, child: Text('${s}x')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Text('${_speed}x',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
              IconButton(
                icon: Icon(
                    _landscape ? Icons.fullscreen_exit : Icons.fullscreen),
                tooltip: _landscape ? '退出全屏' : '全屏',
                onPressed: _toggleFullscreen,
              ),
            ],
          ),
        ),
      ],
    );

    if (_landscape) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: Center(child: player)),
              Container(color: Colors.white, child: controls),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: '分享',
            onPressed: () => SharePlus.instance.share(ShareParams(text: '【电工通】${widget.title}')),
          ),
        ],
      ),
      body: ListView(
        children: [
          player,
          controls,
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                if (widget.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(widget.subtitle,
                      style:
                          const TextStyle(color: AppColors.textSecondary)),
                ],
                if (widget.note.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline,
                            size: 18, color: AppColors.amberDark),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(widget.note,
                                style: const TextStyle(fontSize: 12))),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
