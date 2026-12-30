/// 电工通实操仿真 —— 接线画布（自绘元件/导线，点选端子连线）。
///
/// 交互：点两个端子连线；点导线删除；点开关/断路器拨动；按钮按住/松开；
/// 双指缩放、拖动平移（InteractiveViewer）；自由模式“移动”下可拖元件。
/// 端子热区 40×40 逻辑单位，画布逻辑宽 440，手机等比缩放后仍可点按。
/// 全部图形 CustomPainter 自绘，不使用任何竞品素材。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'sim_engine.dart';
import 'sim_model.dart';
import 'sim_tasks.dart' show simCanvasWidth;

const _liveColor = Color(0xFFC62828);
const _neutralColor = Color(0xFF1565C0);
const _earthColor = Color(0xFF2E7D32);

class SimCanvas extends StatelessWidget {
  const SimCanvas({
    super.key,
    required this.components,
    required this.wires,
    required this.result,
    required this.canvasHeight,
    required this.motorAngle,
    this.selectedTerminalId,
    this.selectedComponentId,
    this.moveMode = false,
    required this.onTerminalTap,
    required this.onWireTap,
    required this.onComponentTap,
    required this.onButtonDown,
    required this.onButtonUp,
    required this.onComponentDrag,
    required this.onCanvasTap,
  });

  final List<SimComponent> components;
  final List<SimWire> wires;
  final SimResult result;
  final double canvasHeight;

  /// 电机旋转动画角度（弧度），由页面 AnimationController 驱动。
  final double motorAngle;

  final String? selectedTerminalId;
  final String? selectedComponentId;

  /// 自由模式移动元件（此时禁用画布平移/缩放，避免手势冲突）。
  final bool moveMode;

  final void Function(SimComponent, SimTerminal) onTerminalTap;
  final void Function(SimWire) onWireTap;
  final void Function(SimComponent) onComponentTap;
  final void Function(SimComponent) onButtonDown;
  final void Function(SimComponent) onButtonUp;
  final void Function(SimComponent, Offset delta) onComponentDrag;
  final VoidCallback onCanvasTap;

  SimPoint? _posOf(String terminalId) {
    for (final c in components) {
      for (final t in c.terminals) {
        if (t.id == terminalId) return c.terminalPos(t);
      }
    }
    return null;
  }

  /// 导线折线路由点（正交走线，像原理图）。
  static List<Offset> wirePoints(Offset a, Offset b) {
    if ((a.dy - b.dy).abs() < 1 || (a.dx - b.dx).abs() < 1) return [a, b];
    final midX = (a.dx + b.dx) / 2;
    return [a, Offset(midX, a.dy), Offset(midX, b.dy), b];
  }

  double _distanceToWire(Offset p, SimWire wire) {
    final a = _posOf(wire.a);
    final b = _posOf(wire.b);
    if (a == null || b == null) return double.infinity;
    final points = wirePoints(Offset(a.x, a.y), Offset(b.x, b.y));
    var best = double.infinity;
    for (var i = 0; i + 1 < points.length; i++) {
      best = math.min(best, _pointSegmentDistance(p, points[i], points[i + 1]));
    }
    return best;
  }

  static double _pointSegmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    var t = ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2;
    t = t.clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  void _handleCanvasTap(Offset local) {
    SimWire? nearest;
    var best = 16.0; // 逻辑单位命中阈值
    for (final wire in wires) {
      final d = _distanceToWire(local, wire);
      if (d < best) {
        best = d;
        nearest = wire;
      }
    }
    if (nearest != null) {
      onWireTap(nearest);
    } else {
      onCanvasTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = width * canvasHeight / simCanvasWidth;
        return SizedBox(
          width: width,
          height: height,
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 3.5,
            boundaryMargin: const EdgeInsets.all(90),
            panEnabled: !moveMode,
            scaleEnabled: !moveMode,
            child: SizedBox(
              width: width,
              height: height,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: simCanvasWidth,
                  height: canvasHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) => _handleCanvasTap(d.localPosition),
                          child: CustomPaint(
                            painter: _SimPainter(
                              components: components,
                              wires: wires,
                              result: result,
                              motorAngle: motorAngle,
                              selectedTerminalId: selectedTerminalId,
                              selectedComponentId: selectedComponentId,
                            ),
                            size: Size(simCanvasWidth, canvasHeight),
                          ),
                        ),
                      ),
                      // 元件本体热区（拨动/按压/移动），端子热区在其上层。
                      for (final c in components)
                        if (moveMode || c.isOperable)
                          Positioned(
                            left: c.x + 12,
                            top: c.y + 8,
                            width: math.max(24, c.w - 24),
                            height: math.max(24, c.h - 16),
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: moveMode
                                  ? () => onComponentTap(c)
                                  : (c.isButton
                                      ? null
                                      : () => onComponentTap(c)),
                              onTapDown: (!moveMode && c.isButton)
                                  ? (_) => onButtonDown(c)
                                  : null,
                              onTapUp: (!moveMode && c.isButton)
                                  ? (_) => onButtonUp(c)
                                  : null,
                              onTapCancel: (!moveMode && c.isButton)
                                  ? () => onButtonUp(c)
                                  : null,
                              onPanUpdate: moveMode
                                  ? (d) => onComponentDrag(c, d.delta)
                                  : null,
                            ),
                          ),
                      // 端子热区 40×40。
                      if (!moveMode)
                        for (final c in components)
                          for (final t in c.terminals)
                            Positioned(
                              left: c.x + t.dx - 20,
                              top: c.y + t.dy - 20,
                              width: 40,
                              height: 40,
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTap: () => onTerminalTap(c, t),
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------ 自绘

class _SimPainter extends CustomPainter {
  _SimPainter({
    required this.components,
    required this.wires,
    required this.result,
    required this.motorAngle,
    required this.selectedTerminalId,
    required this.selectedComponentId,
  });

  final List<SimComponent> components;
  final List<SimWire> wires;
  final SimResult result;
  final double motorAngle;
  final String? selectedTerminalId;
  final String? selectedComponentId;

  @override
  bool shouldRepaint(covariant _SimPainter oldDelegate) => true;

  Offset _pos(String terminalId) {
    for (final c in components) {
      for (final t in c.terminals) {
        if (t.id == terminalId) {
          final p = c.terminalPos(t);
          return Offset(p.x, p.y);
        }
      }
    }
    return Offset.zero;
  }

  Color _potentialColor(Set<String> labels) {
    if (labels.any(SimEngine.liveLabels.contains)) return _liveColor;
    if (labels.contains('N')) return _neutralColor;
    if (labels.contains('PE')) return _earthColor;
    return AppColors.navy.withValues(alpha: 0.55);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 背景与网格
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xFFFBFCFE));
    final grid = Paint()
      ..color = AppColors.divider.withValues(alpha: 0.55)
      ..strokeWidth = 0.6;
    for (var x = 0.0; x <= size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y <= size.height; y += 22) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // 导线（先画，元件盖住端部）
    for (final wire in wires) {
      final a = _pos(wire.a);
      final b = _pos(wire.b);
      final labels = result.potentials[wire.a] ?? const <String>{};
      final paint = Paint()
        ..color = _potentialColor(labels)
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final points = SimCanvas.wirePoints(a, b);
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }

    for (final c in components) {
      _drawComponent(canvas, c);
    }
    for (final c in components) {
      for (final t in c.terminals) {
        _drawTerminal(canvas, c, t);
      }
    }
  }

  void _text(Canvas canvas, String text, Offset at,
      {double size = 10,
      Color color = AppColors.textPrimary,
      bool bold = false,
      bool center = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas,
        center ? at - Offset(painter.width / 2, painter.height / 2) : at);
  }

  void _line(Canvas canvas, Offset a, Offset b, Color color,
      [double width = 2]) {
    canvas.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round);
  }

  bool _groupEnergized(SimComponent c) =>
      c.groupId != null && result.energizedGroups.contains(c.groupId);

  bool _groupTripped(SimComponent c) => components
      .any((o) => o.groupId != null && o.groupId == c.groupId && o.tripped);

  bool _groupElapsed(SimComponent c) => components.any(
      (o) => o.groupId != null && o.groupId == c.groupId && o.timerElapsed);

  /// 触点类元件当前是否导通（画刀闸开合）。
  bool _contactClosed(SimComponent c) => switch (c.type) {
        SimComponentType.contactorMain ||
        SimComponentType.contactorAuxNO =>
          _groupEnergized(c),
        SimComponentType.contactorAuxNC => !_groupEnergized(c),
        SimComponentType.thermalMain ||
        SimComponentType.thermalNC =>
          !_groupTripped(c),
        SimComponentType.timerNO => _groupElapsed(c),
        SimComponentType.timerNC => !_groupElapsed(c),
        _ => false,
      };

  void _drawComponent(Canvas canvas, SimComponent c) {
    final rect = Rect.fromLTWH(c.x, c.y, c.w, c.h);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(9));
    final isCoil = c.type == SimComponentType.contactorCoil ||
        c.type == SimComponentType.timerCoil;
    final coilOn = isCoil && (result.coilEnergized[c.id] ?? false);
    final lampOn =
        c.type == SimComponentType.lamp && (result.lampOn[c.id] ?? false);
    final tripped = c.tripped ||
        (c.type == SimComponentType.thermalMain && _groupTripped(c)) ||
        (c.type == SimComponentType.thermalNC && _groupTripped(c));

    // 灯发光（元件框外光晕）
    if (lampOn) {
      for (final (radius, alpha) in [
        (52.0, 0.16),
        (38.0, 0.24),
        (26.0, 0.32)
      ]) {
        canvas.drawCircle(rect.center, radius,
            Paint()..color = AppColors.amber.withValues(alpha: alpha));
      }
    }

    final fillColor = c.isPower
        ? AppColors.navy
        : coilOn
            ? AppColors.amber.withValues(alpha: 0.45)
            : lampOn
                ? AppColors.amber.withValues(alpha: 0.35)
                : Colors.white;
    canvas.drawRRect(rrect, Paint()..color = fillColor);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = tripped || c.blown
            ? AppColors.danger
            : selectedComponentId == c.id
                ? AppColors.amberDark
                : AppColors.navy
        ..strokeWidth = selectedComponentId == c.id ? 2.6 : 1.6
        ..style = PaintingStyle.stroke,
    );

    final center = Offset(rect.center.dx, rect.top + (c.h - 18) / 2);
    final ink = c.isPower ? Colors.white : AppColors.navy;

    switch (c.type) {
      case SimComponentType.powerSingle:
      case SimComponentType.powerThree:
        _text(canvas, '⚡', center + const Offset(0, -4),
            size: 18, color: AppColors.amber, center: true);
      case SimComponentType.breaker:
        // 手柄：合闸竖直、分闸倾斜、跳闸红色中间位
        final pivot = center + const Offset(0, 10);
        final tip = tripped
            ? center + const Offset(9, -8)
            : c.on
                ? center + const Offset(0, -14)
                : center + const Offset(-11, -6);
        _line(canvas, pivot, tip, tripped ? AppColors.danger : AppColors.navy,
            3.4);
        canvas.drawCircle(pivot, 3.4, Paint()..color = AppColors.navy);
        if (tripped) {
          _text(canvas, '跳闸', center + const Offset(0, -20),
              size: 9, color: AppColors.danger, bold: true, center: true);
        }
      case SimComponentType.fuse:
        final fr = Rect.fromCenter(center: center, width: 30, height: 13);
        canvas.drawRect(
            fr,
            Paint()
              ..color = AppColors.navy
              ..strokeWidth = 1.8
              ..style = PaintingStyle.stroke);
        if (c.blown) {
          _line(canvas, fr.topLeft, fr.bottomRight, AppColors.danger, 2.2);
          _line(canvas, fr.topRight, fr.bottomLeft, AppColors.danger, 2.2);
          _text(canvas, '熔断', center + const Offset(0, -17),
              size: 9, color: AppColors.danger, bold: true, center: true);
        } else {
          _line(canvas, fr.centerLeft, fr.centerRight, AppColors.navy, 1.6);
        }
      case SimComponentType.switchSingle:
        final pivot = Offset(c.x + 14, center.dy);
        final contact = Offset(c.x + c.w - 14, center.dy);
        canvas.drawCircle(pivot, 3.2, Paint()..color = AppColors.navy);
        canvas.drawCircle(contact, 3.2, Paint()..color = AppColors.navy);
        _line(canvas, pivot, c.on ? contact : contact + const Offset(-5, -13),
            AppColors.navy, 2.8);
        _text(canvas, c.on ? '合' : '分', center + const Offset(0, -17),
            size: 9, color: AppColors.textSecondary, center: true);
      case SimComponentType.switchDouble:
        final comT = c.terminal('com');
        final com = Offset(c.x + comT.dx, c.y + comT.dy);
        final target = c.terminal(c.position == 0 ? 'a' : 'b');
        final targetPos = Offset(c.x + target.dx, c.y + target.dy);
        final inset = c.flipped ? const Offset(-14, 0) : const Offset(14, 0);
        _line(canvas, com + inset, targetPos - inset, AppColors.navy, 2.8);
        canvas.drawCircle(com + inset, 3.2, Paint()..color = AppColors.navy);
      case SimComponentType.buttonNO:
      case SimComponentType.buttonNC:
        final pressed = c.on;
        canvas.drawCircle(
          center,
          13,
          Paint()
            ..color = pressed
                ? AppColors.amber
                : (c.type == SimComponentType.buttonNC
                    ? AppColors.danger.withValues(alpha: 0.75)
                    : AppColors.success.withValues(alpha: 0.75)),
        );
        canvas.drawCircle(
          center,
          13,
          Paint()
            ..color = AppColors.navy
            ..strokeWidth = 1.6
            ..style = PaintingStyle.stroke,
        );
        _text(canvas, c.type == SimComponentType.buttonNO ? '常开' : '常闭',
            center + const Offset(0, -20),
            size: 9, color: AppColors.textSecondary, center: true);
      case SimComponentType.contactorCoil:
      case SimComponentType.timerCoil:
        // 线圈：三个半圆弧
        final coilPaint = Paint()
          ..color = coilOn ? AppColors.amberDark : AppColors.navy
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke;
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(
            Rect.fromCenter(
                center: center + Offset(-14 + i * 14.0, 0),
                width: 15,
                height: 22),
            -math.pi / 2,
            math.pi,
            false,
            coilPaint,
          );
        }
        if (coilOn) {
          _text(canvas, '吸合', center + const Offset(0, -20),
              size: 9, color: AppColors.amberDark, bold: true, center: true);
        }
      case SimComponentType.contactorMain:
      case SimComponentType.thermalMain:
        final closed = _contactClosed(c);
        for (var i = 1; i <= 3; i++) {
          final top = c.terminalPos(c.terminal('in$i'));
          final bottom = c.terminalPos(c.terminal('out$i'));
          final a = Offset(top.x, c.y + 14);
          final b = Offset(bottom.x, c.y + c.h - 26);
          _line(canvas, a, closed ? b : b + const Offset(-8, -9),
              closed ? AppColors.success : AppColors.navy, 2.4);
        }
        if (tripped) {
          _text(canvas, '过载动作', center + const Offset(0, -20),
              size: 9, color: AppColors.danger, bold: true, center: true);
        }
      case SimComponentType.contactorAuxNO:
      case SimComponentType.contactorAuxNC:
      case SimComponentType.thermalNC:
      case SimComponentType.timerNO:
      case SimComponentType.timerNC:
        final closed = _contactClosed(c);
        final a = Offset(c.x + 14, center.dy);
        final b = Offset(c.x + c.w - 14, center.dy);
        canvas.drawCircle(a, 3, Paint()..color = AppColors.navy);
        canvas.drawCircle(b, 3, Paint()..color = AppColors.navy);
        _line(canvas, a, closed ? b : b + const Offset(-5, -12),
            closed ? AppColors.success : AppColors.navy, 2.6);
        final kind = switch (c.type) {
          SimComponentType.contactorAuxNO => '常开',
          SimComponentType.contactorAuxNC => '常闭',
          SimComponentType.thermalNC => 'FR常闭',
          SimComponentType.timerNO => '延时常开',
          _ => '延时常闭',
        };
        _text(canvas, kind, center + const Offset(0, -17),
            size: 9, color: AppColors.textSecondary, center: true);
      case SimComponentType.motor:
        final state = result.motorState[c.id] ?? MotorState.off;
        final running =
            state == MotorState.forward || state == MotorState.reverse;
        canvas.drawCircle(
          center,
          24,
          Paint()
            ..color = running
                ? AppColors.amber.withValues(alpha: 0.35)
                : Colors.white,
        );
        canvas.drawCircle(
          center,
          24,
          Paint()
            ..color = AppColors.navy
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke,
        );
        // 转子叶片（运行时旋转，方向随正/反转）
        final dir = state == MotorState.reverse ? -1.0 : 1.0;
        for (var i = 0; i < 3; i++) {
          final angle = dir * motorAngle + i * 2 * math.pi / 3;
          _line(
            canvas,
            center,
            center + Offset(math.cos(angle), math.sin(angle)) * 19,
            running ? AppColors.amberDark : AppColors.textSecondary,
            3,
          );
        }
        canvas.drawCircle(center, 4, Paint()..color = AppColors.navy);
        _text(canvas, 'M', center + const Offset(30, -16),
            size: 13, color: AppColors.navy, bold: true, center: true);
        if (running) {
          _text(canvas, state == MotorState.forward ? '正转' : '反转',
              center + const Offset(0, 33),
              size: 9, color: AppColors.success, bold: true, center: true);
        }
      case SimComponentType.lamp:
        canvas.drawCircle(
          center,
          19,
          Paint()..color = lampOn ? AppColors.amber : Colors.white,
        );
        canvas.drawCircle(
          center,
          19,
          Paint()
            ..color = AppColors.navy
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke,
        );
        _line(canvas, center + const Offset(-13, -13),
            center + const Offset(13, 13), AppColors.navy, 1.8);
        _line(canvas, center + const Offset(13, -13),
            center + const Offset(-13, 13), AppColors.navy, 1.8);
      case SimComponentType.socket:
        final live = result.socketLive[c.id] ?? false;
        for (final dy in [-13.0, 13.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: center + Offset(dy == -13 ? -8 : 8, dy * 0.4),
                    width: 5,
                    height: 13),
                const Radius.circular(2)),
            Paint()..color = AppColors.navy,
          );
        }
        canvas.drawCircle(
            center + const Offset(0, -14), 3, Paint()..color = _earthColor);
        if (live) {
          _text(canvas, '有电', center + const Offset(0, 22),
              size: 9, color: AppColors.success, bold: true, center: true);
        }
    }

    // 元件名（框内底部）
    _text(canvas, c.label, Offset(rect.center.dx, rect.bottom - 9),
        size: 10, color: ink, bold: true, center: true);
  }

  void _drawTerminal(Canvas canvas, SimComponent c, SimTerminal t) {
    final p = Offset(c.x + t.dx, c.y + t.dy);
    final labels = result.potentials[t.id] ?? const <String>{};
    final selected = selectedTerminalId == t.id;
    if (selected) {
      canvas.drawCircle(
          p, 13, Paint()..color = AppColors.amber.withValues(alpha: 0.45));
      canvas.drawCircle(
        p,
        13,
        Paint()
          ..color = AppColors.amberDark
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke,
      );
    }
    canvas.drawCircle(p, 6, Paint()..color = Colors.white);
    canvas.drawCircle(
      p,
      6,
      Paint()
        ..color = _potentialColor(labels)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(p, 2.4, Paint()..color = _potentialColor(labels));

    // 端子名：朝框内侧标注，避免压住导线。
    final Offset labelAt;
    if (t.dy == 0) {
      labelAt = p + const Offset(0, 13);
    } else if (t.dy == c.h) {
      labelAt = p + const Offset(0, -13);
    } else if (t.dx == 0) {
      labelAt = p + const Offset(14, 0);
    } else {
      labelAt = p + const Offset(-14, 0);
    }
    _text(canvas, t.name, labelAt,
        size: 9,
        color: c.isPower ? Colors.white : AppColors.textSecondary,
        bold: true,
        center: true);
  }
}
