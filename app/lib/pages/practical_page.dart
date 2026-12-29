import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 实操接线：原生页，原理图用 CustomPainter 自绘示意，内容为自创通用电工知识。
/// 明确标注：仅学习示意，实际作业须持证并按规程断电验电。
enum DiagramKind { singleSwitch, doubleSwitch, rcd, motor, ct, socket }

class PracticalTopic {
  const PracticalTopic({
    required this.title,
    required this.summary,
    required this.kind,
    required this.components,
    required this.steps,
    required this.safety,
  });
  final String title;
  final String summary;
  final DiagramKind kind;
  final List<String> components;
  final List<String> steps;
  final List<String> safety;
}

const practicalTopics = <PracticalTopic>[
  PracticalTopic(
    title: '单控开关控制照明灯',
    summary: '一个开关控制一盏灯的最基础回路：火线经开关进灯，零线直达灯座。',
    kind: DiagramKind.singleSwitch,
    components: [
      '断路器 QF：回路过载与短路保护',
      '单控开关 S：串联在火线中通断回路',
      '灯具 EL：负载，额定电压与电源匹配',
      '导线：火线 L、零线 N，颜色区分不得混用',
    ],
    steps: [
      '断电并验电，确认回路无电后再接线',
      '火线 L 先进断路器，再进开关进线端',
      '开关出线接灯座中心触点，零线 N 接灯座螺口',
      '检查绝缘与压接牢固，合闸试灯',
    ],
    safety: [
      '开关必须控制火线，严禁开关控制零线',
      '螺口灯座中心触点接火线、螺口接零线',
      '接线前断电验电，工具绝缘完好',
    ],
  ),
  PracticalTopic(
    title: '双控开关两地控制一灯',
    summary: '楼梯、走廊常用：两个双控开关任意一处都能开灯关灯。',
    kind: DiagramKind.doubleSwitch,
    components: [
      '双控开关 S1、S2：各有 1 个公共端、2 个触点端',
      '两根联络线：连接两个开关的对应触点端',
      '灯具 EL 与断路器 QF',
    ],
    steps: [
      '火线 L 接 S1 公共端',
      'S1 两触点端与 S2 两触点端一一对应连接',
      'S2 公共端出线接灯，零线 N 直达灯座',
      '两处分别拨动开关验证均可通断',
    ],
    safety: [
      '公共端不得接错，错接会出现一处失效',
      '联络线同管敷设，注意绝缘与标识',
      '断电验电后施工，合闸前复查',
    ],
  ),
  PracticalTopic(
    title: '漏电保护器（RCD）接线',
    summary: '剩余电流保护：火线零线同穿检测线圈，漏电时快速跳闸。',
    kind: DiagramKind.rcd,
    components: [
      '漏电保护器 RCD：额定漏电动作电流一般 30mA',
      '负载：家用回路或插座回路',
      '保护地线 PE：接设备外壳与插座地孔',
      '试验按钮：每月按一次验证动作可靠',
    ],
    steps: [
      '电源 L、N 分别接 RCD 进线端（注意标识）',
      'RCD 出线 L、N 接负载回路',
      'PE 线单独连接，不经过 RCD',
      '合闸后按试验按钮，应立即跳闸',
    ],
    safety: [
      '零线不得重复接地，否则误动作或拒动',
      'RCD 不能替代断路器的过载短路保护（或选带保护型）',
      '跳闸后先查漏电原因，严禁强行合闸',
    ],
  ),
  PracticalTopic(
    title: '三相电机正反转（原理示意）',
    summary: '两个接触器交换任意两相相序实现反转，电气与机械双重互锁防短路。',
    kind: DiagramKind.motor,
    components: [
      '断路器 QF：主回路保护',
      '接触器 KM1（正转）、KM2（反转）',
      '热继电器 FR：过载保护',
      '三相电机 M：U、V、W 三端',
    ],
    steps: [
      '三相电源经 QF 分别进 KM1、KM2 主触点',
      'KM2 出线任意两相对调后与 KM1 出线并接电机',
      '控制回路中 KM1、KM2 常闭辅助触点互锁',
      '先点动试转确认方向，再正式运行',
    ],
    safety: [
      '互锁失效会造成相间短路，必须双重互锁',
      '换向须等电机停稳，防止反接制动冲击',
      '电机外壳可靠接 PE，绝缘检测合格再通电',
    ],
  ),
  PracticalTopic(
    title: '电流互感器（CT）接线',
    summary: '大电流按变比变换为小电流供仪表测量，二次侧严禁开路。',
    kind: DiagramKind.ct,
    components: [
      '电流互感器 CT：一次侧串联/穿心，标明变比',
      '电流表 A：量程与二次额定电流匹配（常用 5A）',
      '二次导线：截面足够，连接牢固',
    ],
    steps: [
      '一次导体按 P1 进、P2 出方向穿过 CT',
      '二次端 S1、S2 接电流表对应端子',
      '二次回路一点接地',
      '核对变比与表计倍率后送电读数',
    ],
    safety: [
      '运行中二次侧严禁开路，会产生高电压危及人身与绝缘',
      '拆表前先用短接片短接二次端子',
      '极性接反会影响计量与保护方向判断',
    ],
  ),
  PracticalTopic(
    title: '插座回路接线（L / N / PE）',
    summary: '单相三孔插座：左零右火上接地，PE 必须可靠连接。',
    kind: DiagramKind.socket,
    components: [
      '三孔插座：L 火线孔、N 零线孔、PE 地线孔',
      '断路器（带漏保）：插座回路保护',
      '导线：L、N、PE 三色区分',
    ],
    steps: [
      '面对插座：左孔接 N、右孔接 L、上孔接 PE',
      'PE 线不得串接借用，须专线到配电箱地排',
      '压线牢固不露铜，面板固定平整',
      '用插座检测仪验相位与地线',
    ],
    safety: [
      '严禁 PE 与 N 混接、严禁地线悬空',
      '潮湿场所插座加防溅盒并配漏保',
      '大功率电器使用专用回路',
    ],
  ),
];

class PracticalPage extends StatelessWidget {
  const PracticalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('实操接线')),
      body: ListView(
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
                Icon(Icons.warning_amber_outlined,
                    size: 18, color: AppColors.amberDark),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '以下为学习原理示意，不能替代现场作业规范。实际接线须由持证人员按规程断电、验电后操作。',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          for (final topic in practicalTopics)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ListTile(
                leading: const Icon(Icons.cable_outlined, color: AppColors.navy),
                title: Text(topic.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(topic.summary,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => pushPage(context, Routes.practicalDetail,
                    PracticalDetailPage(topic: topic)),
              ),
            ),
        ],
      ),
    );
  }
}

class PracticalDetailPage extends StatelessWidget {
  const PracticalDetailPage({super.key, required this.topic});
  final PracticalTopic topic;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(topic.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  AspectRatio(
                    aspectRatio: 340 / 240,
                    child: CustomPaint(
                      painter: WiringDiagramPainter(topic.kind),
                      size: Size.infinite,
                    ),
                  ),
                  const Divider(),
                  const Wrap(
                    spacing: 14,
                    children: [
                      _Legend(color: Color(0xFFC62828), label: '火线 L'),
                      _Legend(color: Color(0xFF1565C0), label: '零线 N'),
                      _Legend(color: Color(0xFF2E7D32), label: '地线 PE'),
                      _Legend(color: AppColors.navy, label: '元件/回路'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(topic.summary, style: const TextStyle(height: 1.6)),
          ),
          const SectionHeader(title: '元件介绍'),
          _bulletCard(topic.components, Icons.memory_outlined),
          const SectionHeader(title: '接线步骤'),
          _bulletCard(topic.steps, Icons.list_alt_outlined, numbered: true),
          const SectionHeader(title: '安全要点'),
          _bulletCard(topic.safety, Icons.health_and_safety_outlined),
        ],
      ),
    );
  }

  Widget _bulletCard(List<String> items, IconData icon, {bool numbered = false}) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (numbered)
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: AppColors.navy,
                        foregroundColor: AppColors.amber,
                        child: Text('${i + 1}',
                            style: const TextStyle(fontSize: 11)),
                      )
                    else
                      Icon(icon, size: 18, color: AppColors.navy),
                    const SizedBox(width: 10),
                    Expanded(child: Text(items[i], style: const TextStyle(height: 1.5))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 16, height: 3, color: color),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}

/// 接线原理图自绘（坐标系 340x240，按画布等比缩放）。
class WiringDiagramPainter extends CustomPainter {
  WiringDiagramPainter(this.kind);
  final DiagramKind kind;

  static const _lColor = Color(0xFFC62828);
  static const _nColor = Color(0xFF1565C0);
  static const _peColor = Color(0xFF2E7D32);
  static const _ink = AppColors.navy;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 340, size.height / 240);
    switch (kind) {
      case DiagramKind.singleSwitch:
        _singleSwitch(canvas);
      case DiagramKind.doubleSwitch:
        _doubleSwitch(canvas);
      case DiagramKind.rcd:
        _rcd(canvas);
      case DiagramKind.motor:
        _motor(canvas);
      case DiagramKind.ct:
        _ct(canvas);
      case DiagramKind.socket:
        _socket(canvas);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant WiringDiagramPainter oldDelegate) =>
      oldDelegate.kind != kind;

  // ---- 绘图原语 ----
  void _wire(Canvas c, List<Offset> points, Color color, [double width = 2.4]) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    c.drawPath(path, paint);
  }

  void _label(Canvas c, String text, Offset at,
      {Color color = _ink, double size = 12, bool bold = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(c, at);
  }

  void _box(Canvas c, Rect rect, String label) {
    final fill = Paint()..color = AppColors.amber.withValues(alpha: 0.18);
    final stroke = Paint()
      ..color = _ink
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    c.drawRRect(rrect, fill);
    c.drawRRect(rrect, stroke);
    _label(c, label, Offset(rect.center.dx - label.length * 4, rect.center.dy - 8),
        bold: true);
  }

  void _dot(Canvas c, Offset at, [Color color = _ink]) {
    c.drawCircle(at, 3.4, Paint()..color = color);
  }

  void _lamp(Canvas c, Offset center) {
    final stroke = Paint()
      ..color = _ink
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    c.drawCircle(center, 17, Paint()..color = AppColors.amber.withValues(alpha: 0.35));
    c.drawCircle(center, 17, stroke);
    _wire(c, [center + const Offset(-11, -11), center + const Offset(11, 11)], _ink, 1.6);
    _wire(c, [center + const Offset(11, -11), center + const Offset(-11, 11)], _ink, 1.6);
    _label(c, 'EL 灯', center + const Offset(-14, 22), size: 11);
  }

  void _switchBlade(Canvas c, Offset pivot, Offset contact) {
    _dot(c, pivot);
    _dot(c, contact);
    _wire(c, [pivot, contact + const Offset(-4, -12)], _ink, 2.6);
  }

  void _ground(Canvas c, Offset at) {
    _wire(c, [at, at + const Offset(0, 12)], _peColor);
    _wire(c, [at + const Offset(-12, 12), at + const Offset(12, 12)], _peColor);
    _wire(c, [at + const Offset(-8, 17), at + const Offset(8, 17)], _peColor);
    _wire(c, [at + const Offset(-4, 22), at + const Offset(4, 22)], _peColor);
    _label(c, 'PE', at + const Offset(16, 6), color: _peColor, bold: true);
  }

  // ---- 各图 ----
  void _singleSwitch(Canvas c) {
    _label(c, 'L 火线', const Offset(8, 34), color: _lColor, bold: true);
    _label(c, 'N 零线', const Offset(8, 184), color: _nColor, bold: true);
    _wire(c, [const Offset(56, 42), const Offset(96, 42)], _lColor);
    _box(c, const Rect.fromLTWH(96, 26, 52, 32), 'QF');
    _wire(c, [const Offset(148, 42), const Offset(196, 42)], _lColor);
    _switchBlade(c, const Offset(196, 42), const Offset(238, 42));
    _label(c, 'S 开关', const Offset(196, 8), size: 11);
    _wire(c, [const Offset(238, 42), const Offset(292, 42), const Offset(292, 88)], _lColor);
    _lamp(c, const Offset(292, 112));
    _wire(c, [const Offset(292, 129), const Offset(292, 192), const Offset(56, 192)], _nColor);
    _label(c, '开关控制火线', const Offset(120, 216), size: 11, color: AppColors.textSecondary);
  }

  void _doubleSwitch(Canvas c) {
    _label(c, 'L', const Offset(10, 104), color: _lColor, bold: true);
    _wire(c, [const Offset(28, 112), const Offset(70, 112)], _lColor);
    _dot(c, const Offset(70, 112));
    _dot(c, const Offset(112, 78));
    _dot(c, const Offset(112, 146));
    _wire(c, [const Offset(70, 112), const Offset(104, 84)], _ink, 2.6);
    _label(c, 'S1', const Offset(70, 132), bold: true);
    _wire(c, [const Offset(112, 78), const Offset(196, 78)], _ink);
    _wire(c, [const Offset(112, 146), const Offset(196, 146)], _ink);
    _label(c, '联络线', const Offset(132, 100), size: 11, color: AppColors.textSecondary);
    _dot(c, const Offset(196, 78));
    _dot(c, const Offset(196, 146));
    _dot(c, const Offset(238, 112));
    _wire(c, [const Offset(238, 112), const Offset(202, 84)], _ink, 2.6);
    _label(c, 'S2', const Offset(214, 132), bold: true);
    _wire(c, [const Offset(238, 112), const Offset(292, 112), const Offset(292, 88)], _lColor);
    _lamp(c, const Offset(292, 64));
    _wire(c, [const Offset(292, 47), const Offset(292, 28), const Offset(28, 28)], _nColor);
    _label(c, 'N 零线直达灯座', const Offset(28, 8), color: _nColor, size: 11, bold: true);
    _label(c, '任一开关均可通断', const Offset(96, 196), size: 11, color: AppColors.textSecondary);
  }

  void _rcd(Canvas c) {
    _label(c, 'L', const Offset(12, 54), color: _lColor, bold: true);
    _label(c, 'N', const Offset(12, 124), color: _nColor, bold: true);
    _wire(c, [const Offset(32, 62), const Offset(110, 62)], _lColor);
    _wire(c, [const Offset(32, 132), const Offset(110, 132)], _nColor);
    _box(c, const Rect.fromLTWH(110, 40, 92, 114), 'RCD');
    _label(c, '30mA', const Offset(138, 122), size: 11);
    _label(c, '试验按钮', const Offset(128, 140), size: 10, color: AppColors.textSecondary);
    _wire(c, [const Offset(202, 62), const Offset(262, 62)], _lColor);
    _wire(c, [const Offset(202, 132), const Offset(262, 132)], _nColor);
    _box(c, const Rect.fromLTWH(262, 62, 58, 70), '负载');
    _wire(c, [const Offset(32, 196), const Offset(291, 196)], _peColor);
    _ground(c, const Offset(291, 174));
    _label(c, 'PE 不经过 RCD', const Offset(96, 206), color: _peColor, size: 11);
  }

  void _motor(Canvas c) {
    const xs = [70.0, 140.0, 210.0];
    const names = ['L1', 'L2', 'L3'];
    for (var i = 0; i < 3; i++) {
      _label(c, names[i], Offset(xs[i] - 8, 6), color: _lColor, bold: true);
      _wire(c, [Offset(xs[i], 26), Offset(xs[i], 52)], _lColor);
    }
    _box(c, const Rect.fromLTWH(44, 52, 192, 30), 'QF 断路器');
    for (final x in xs) {
      _wire(c, [Offset(x, 82), Offset(x, 104)], _lColor);
    }
    _box(c, const Rect.fromLTWH(30, 104, 104, 34), 'KM1 正转');
    _box(c, const Rect.fromLTWH(146, 104, 104, 34), 'KM2 反转');
    _label(c, '互锁', const Offset(134, 112), size: 11, color: AppColors.danger, bold: true);
    // KM1 直通、KM2 两相对调（交叉示意）
    _wire(c, [const Offset(56, 138), const Offset(120, 176)], _ink);
    _wire(c, [const Offset(82, 138), const Offset(146, 176)], _ink);
    _wire(c, [const Offset(108, 138), const Offset(172, 176)], _ink);
    _wire(c, [const Offset(172, 138), const Offset(120, 176)], AppColors.amberDark);
    _wire(c, [const Offset(224, 138), const Offset(172, 176)], AppColors.amberDark);
    _label(c, '任意两相对调', const Offset(196, 146), size: 10, color: AppColors.amberDark);
    final stroke = Paint()
      ..color = _ink
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    c.drawCircle(const Offset(146, 202), 24,
        Paint()..color = AppColors.amber.withValues(alpha: 0.3));
    c.drawCircle(const Offset(146, 202), 24, stroke);
    _label(c, 'M', const Offset(138, 192), size: 18, bold: true);
    _label(c, 'U', const Offset(112, 160), size: 11);
    _label(c, 'V', const Offset(140, 160), size: 11);
    _label(c, 'W', const Offset(166, 160), size: 11);
    _ground(c, const Offset(196, 196));
  }

  void _ct(Canvas c) {
    _label(c, '一次侧（大电流）', const Offset(16, 30), color: _lColor, size: 11, bold: true);
    _wire(c, [const Offset(16, 76), const Offset(324, 76)], _lColor, 4);
    _label(c, 'P1', const Offset(96, 54), bold: true);
    _label(c, 'P2', const Offset(226, 54), bold: true);
    final stroke = Paint()
      ..color = _ink
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    c.drawOval(const Rect.fromLTWH(128, 44, 84, 96), stroke);
    c.drawOval(const Rect.fromLTWH(142, 56, 56, 72), stroke);
    _label(c, 'CT', const Offset(158, 146), bold: true);
    _label(c, 'S1', const Offset(128, 168), bold: true);
    _label(c, 'S2', const Offset(196, 168), bold: true);
    _wire(c, [const Offset(138, 140), const Offset(138, 196), const Offset(238, 196)], _ink);
    _wire(c, [const Offset(202, 140), const Offset(202, 182), const Offset(262, 182)], _ink);
    c.drawCircle(const Offset(282, 189), 20,
        Paint()..color = Colors.white);
    c.drawCircle(const Offset(282, 189), 20,
        Paint()
          ..color = _ink
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke);
    _label(c, 'A', const Offset(276, 180), size: 16, bold: true);
    _label(c, '电流表', const Offset(258, 214), size: 11);
    _label(c, '二次侧严禁开路！', const Offset(16, 214),
        color: AppColors.danger, size: 12, bold: true);
  }

  void _socket(Canvas c) {
    _label(c, 'L 火线', const Offset(8, 44), color: _lColor, bold: true);
    _label(c, 'N 零线', const Offset(8, 104), color: _nColor, bold: true);
    _label(c, 'PE 地线', const Offset(8, 164), color: _peColor, bold: true);
    _wire(c, [const Offset(64, 52), const Offset(238, 52), const Offset(238, 96)], _lColor);
    _wire(c, [const Offset(64, 112), const Offset(170, 112)], _nColor);
    _wire(c, [const Offset(64, 172), const Offset(204, 172), const Offset(204, 140)], _peColor);
    _box(c, const Rect.fromLTWH(140, 62, 128, 104), '');
    _label(c, '插座', const Offset(188, 70), bold: true);
    _dot(c, const Offset(170, 112), _nColor);
    _label(c, 'N 左', const Offset(152, 120), color: _nColor, size: 11, bold: true);
    _dot(c, const Offset(238, 112), _lColor);
    _label(c, 'L 右', const Offset(220, 120), color: _lColor, size: 11, bold: true);
    _dot(c, const Offset(204, 96), _peColor);
    _label(c, 'PE 上', const Offset(188, 100), color: _peColor, size: 11, bold: true);
    _label(c, '左零右火上接地', const Offset(140, 196),
        size: 12, bold: true, color: AppColors.textSecondary);
  }
}
