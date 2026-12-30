/// 电工通实操仿真 —— 仿真操作页（任务/自由模式）。
///
/// 低压仿真：接线 → 通电 → 引擎真实求解（灯亮/电机转/短路跳闸/自锁保持）。
/// 高压实操不做仿真，由自学内容覆盖。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'sim_canvas.dart';
import 'sim_engine.dart';
import 'sim_model.dart';
import 'sim_tasks.dart';

/// 本模块路由名（父级接入口时使用；不改 common.dart 的 Routes）。
abstract final class SimulationRoutes {
  static const home = '/simulation';
  static const task = '/simulation-task';
  static const free = '/simulation-free';
}

/// 仿真操作页：task 非空为任务模式，空为自由创作模式。
class SimulationPlayPage extends StatefulWidget {
  const SimulationPlayPage({super.key, required this.task});
  final SimTask? task;

  @override
  State<SimulationPlayPage> createState() => _SimulationPlayPageState();
}

class _SimulationPlayPageState extends State<SimulationPlayPage>
    with SingleTickerProviderStateMixin {
  late List<SimComponent> _components;
  List<SimWire> _wires = [];
  bool _powerOn = false;
  late SimResult _result;
  Set<String> _prevEnergized = {};
  String? _selectedTerminalId;
  String? _selectedComponentId;
  bool _moveMode = false;
  SimGradeResult? _grade;
  String? _alert;
  int _wireSeq = 0;
  int _compSeq = 0;
  final Map<String, int> _groupSeq = {};
  final Map<String, Timer> _ktTimers = {};

  late final AnimationController _motorController;

  bool get _isFree => widget.task == null;
  double get _canvasHeight => widget.task?.canvasHeight ?? 720;

  @override
  void initState() {
    super.initState();
    _motorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
    _components = widget.task?.buildComponents() ?? _freeInitial();
    _applySolve();
  }

  @override
  void dispose() {
    _motorController.dispose();
    for (final t in _ktTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  List<SimComponent> _freeInitial() => [
        createComponent(SimComponentType.powerSingle,
            id: 'power', label: '电源', x: 16, y: 24),
        createComponent(SimComponentType.breaker,
            id: 'qf', label: 'QF 断路器', x: 160, y: 32, variant: 2, on: true),
        createComponent(SimComponentType.lamp,
            id: 'el', label: 'EL 灯', x: 300, y: 36),
      ];

  // ---------------------------------------------------------- 求解与状态

  /// 求解并回写保护动作/时间继电器复位（不含 setState）。
  void _applySolve() {
    _result = SimEngine.solve(_components, _wires,
        powerOn: _powerOn, previousEnergized: _prevEnergized);
    _prevEnergized = _result.energizedGroups;
    for (final c in _components) {
      if (_result.newlyTripped.contains(c.id)) c.tripped = true;
      if (_result.newlyBlown.contains(c.id)) c.blown = true;
    }
    if (_result.shortCircuit) {
      _alert = _result.messages.first;
    }
    // KT 线圈失电 → 延时复位后重求解。
    var ktReset = false;
    for (final c in _components) {
      if (c.type == SimComponentType.timerCoil &&
          c.timerElapsed &&
          !(_result.coilEnergized[c.id] ?? false)) {
        for (final o in _components) {
          if (o.groupId == c.groupId) o.timerElapsed = false;
        }
        ktReset = true;
      }
    }
    if (ktReset) {
      _result = SimEngine.solve(_components, _wires,
          powerOn: _powerOn, previousEnergized: _prevEnergized);
      _prevEnergized = _result.energizedGroups;
    }
  }

  void _refresh() {
    setState(_applySolve);
    _scheduleKtTimers();
  }

  /// KT 线圈得电后约 3 秒置位延时到时（星三角切换）。
  void _scheduleKtTimers() {
    for (final c in _components) {
      if (c.type != SimComponentType.timerCoil || c.groupId == null) {
        continue;
      }
      final group = c.groupId!;
      final energized = _result.coilEnergized[c.id] ?? false;
      if (energized && !c.timerElapsed) {
        _ktTimers.putIfAbsent(
          group,
          () => Timer(const Duration(seconds: 3), () {
            _ktTimers.remove(group);
            if (!mounted) return;
            for (final o in _components) {
              if (o.groupId == group) o.timerElapsed = true;
            }
            _refresh();
          }),
        );
      } else if (!energized) {
        _ktTimers.remove(group)?.cancel();
      }
    }
  }

  // ---------------------------------------------------------- 画布交互

  void _onTerminalTap(SimComponent comp, SimTerminal terminal) {
    final selected = _selectedTerminalId;
    if (selected == null) {
      setState(() => _selectedTerminalId = terminal.id);
      return;
    }
    if (selected == terminal.id) {
      setState(() => _selectedTerminalId = null);
      return;
    }
    final exists = _wires.any((w) =>
        (w.a == selected && w.b == terminal.id) ||
        (w.b == selected && w.a == terminal.id));
    if (exists) {
      showSnack(context, '这两个端子已经连线');
      setState(() => _selectedTerminalId = null);
      return;
    }
    _wires = [
      ..._wires,
      SimWire(id: 'w${_wireSeq++}', a: selected, b: terminal.id),
    ];
    _selectedTerminalId = null;
    _grade = null;
    _refresh();
  }

  void _onWireTap(SimWire wire) {
    _wires = _wires.where((w) => w.id != wire.id).toList();
    _grade = null;
    _refresh();
    showSnack(context, '已删除导线');
  }

  void _onComponentTap(SimComponent comp) {
    if (_moveMode) {
      setState(() => _selectedComponentId = comp.id);
      return;
    }
    switch (comp.type) {
      case SimComponentType.breaker:
        if (comp.tripped) {
          comp.tripped = false;
          comp.on = true;
          _alert = null;
        } else {
          comp.on = !comp.on;
        }
      case SimComponentType.switchSingle:
        comp.on = !comp.on;
      case SimComponentType.switchDouble:
        comp.position = comp.position == 0 ? 1 : 0;
      default:
        return;
    }
    _refresh();
  }

  void _onButtonDown(SimComponent comp) {
    comp.on = true;
    _refresh();
  }

  void _onButtonUp(SimComponent comp) {
    if (!comp.on) return;
    comp.on = false;
    _refresh();
  }

  void _onComponentDrag(SimComponent comp, Offset delta) {
    setState(() {
      comp.x = (comp.x + delta.dx).clamp(0, simCanvasWidth - comp.w);
      comp.y = (comp.y + delta.dy).clamp(0, _canvasHeight - comp.h);
      _selectedComponentId = comp.id;
    });
  }

  // ---------------------------------------------------------- 工具栏动作

  void _setPower(bool value) {
    _powerOn = value;
    if (!value) {
      _prevEnergized = {};
      _alert = null;
      for (final t in _ktTimers.values) {
        t.cancel();
      }
      _ktTimers.clear();
      for (final c in _components) {
        c.timerElapsed = false;
        if (c.isButton) c.on = false;
      }
    }
    _refresh();
  }

  void _resetAll() {
    _components = widget.task?.buildComponents() ?? _freeInitial();
    _wires = [];
    _powerOn = false;
    _prevEnergized = {};
    _selectedTerminalId = null;
    _selectedComponentId = null;
    _grade = null;
    _alert = null;
    _refresh();
  }

  void _resetProtection() {
    for (final c in _components) {
      c.tripped = false;
      c.blown = false;
      c.timerElapsed = false;
      if (c.type == SimComponentType.breaker) c.on = true;
    }
    _alert = null;
    _refresh();
  }

  bool get _hasThermal => _components.any((c) =>
      c.type == SimComponentType.thermalNC ||
      c.type == SimComponentType.thermalMain);

  bool get _thermalTripped => _components.any((c) =>
      (c.type == SimComponentType.thermalNC ||
          c.type == SimComponentType.thermalMain) &&
      c.tripped);

  void _toggleThermalOverload() {
    final target = !_thermalTripped;
    for (final c in _components) {
      if (c.type == SimComponentType.thermalNC ||
          c.type == SimComponentType.thermalMain) {
        c.tripped = target;
      }
    }
    _refresh();
    showSnack(context, target ? '已模拟 FR 过载动作（常闭断开）' : 'FR 已复位');
  }

  void _showReference() {
    final task = widget.task!;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('参考接法'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < task.referenceSteps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('${i + 1}. ${task.referenceSteps[i]}',
                      style: const TextStyle(height: 1.5)),
                ),
              const Text('一键显示将用参考连线替换当前接线。',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _wires = referenceWireList(task);
              _grade = null;
              _alert = null;
              _refresh();
              showSnack(context, '已显示参考连线，合上通电开关试运行');
            },
            child: const Text('一键显示参考连线'),
          ),
        ],
      ),
    );
  }

  void _runGrade() {
    final task = widget.task!;
    setState(() {
      _grade = task.grade(_components, _wires);
    });
    showSnack(
        context,
        _grade!.passed
            ? '判分通过，全部检查合格'
            : '判分未通过（${_grade!.passedCount}/${_grade!.checks.length}），看下方原因');
  }

  // ---------------------------------------------------------- 自由模式元件库

  String _newGroup(String prefix) {
    final n = (_groupSeq[prefix] ?? 0) + 1;
    _groupSeq[prefix] = n;
    return '$prefix$n';
  }

  String _lastGroup(String prefix) {
    for (final c in _components.reversed) {
      if (c.groupId != null && c.groupId!.startsWith(prefix)) {
        return c.groupId!;
      }
    }
    return _newGroup(prefix);
  }

  /// 找一个不重叠的放置点（粗网格扫描）。
  Offset _freeSpot(double w, double h) {
    for (var y = 16.0; y + h < _canvasHeight; y += 108) {
      for (var x = 16.0; x + w < simCanvasWidth; x += 108) {
        final overlaps = _components.any((c) =>
            x < c.x + c.w + 8 &&
            x + w + 8 > c.x &&
            y < c.y + c.h + 8 &&
            y + h + 8 > c.y);
        if (!overlaps) return Offset(x, y);
      }
    }
    return const Offset(16, 16);
  }

  void _addComponent(SimComponentType type, String label,
      {String? groupId, int variant = 0, bool on = false, Offset? at}) {
    final probe = createComponent(type,
        id: 'probe', label: label, x: 0, y: 0, variant: variant);
    final spot = at ?? _freeSpot(probe.w, probe.h);
    _components = [
      ..._components,
      createComponent(
        type,
        id: 'c${_compSeq++}',
        label: label,
        x: spot.dx.clamp(0, simCanvasWidth - probe.w),
        y: spot.dy.clamp(0, _canvasHeight - probe.h),
        groupId: groupId,
        variant: variant,
        on: on,
      ),
    ];
  }

  void _addFromPalette(String kind) {
    setState(() {
      switch (kind) {
        case 'kmSet':
          final g = _newGroup('km');
          final n = g.substring(2);
          final base = _freeSpot(220, 220);
          _addComponent(SimComponentType.contactorCoil, 'KM$n 线圈',
              groupId: g, at: base);
          _addComponent(SimComponentType.contactorMain, 'KM$n 主触点',
              groupId: g, at: base + const Offset(116, 0));
          _addComponent(SimComponentType.contactorAuxNO, 'KM$n 辅助常开',
              groupId: g, at: base + const Offset(0, 108));
          _addComponent(SimComponentType.contactorAuxNC, 'KM$n 辅助常闭',
              groupId: g, at: base + const Offset(116, 108));
        case 'frSet':
          final g = _newGroup('fr');
          final n = g.substring(2);
          final base = _freeSpot(220, 110);
          _addComponent(SimComponentType.thermalMain, 'FR$n 热继电器',
              groupId: g, at: base);
          _addComponent(SimComponentType.thermalNC, 'FR$n 常闭',
              groupId: g, at: base + const Offset(116, 0));
        case 'ktSet':
          final g = _newGroup('kt');
          final n = g.substring(2);
          final base = _freeSpot(220, 220);
          _addComponent(SimComponentType.timerCoil, 'KT$n 时间继电器',
              groupId: g, at: base);
          _addComponent(SimComponentType.timerNO, 'KT$n 延时常开',
              groupId: g, at: base + const Offset(116, 0));
          _addComponent(SimComponentType.timerNC, 'KT$n 延时常闭',
              groupId: g, at: base + const Offset(0, 108));
        case 'kmCoil':
          _addComponent(SimComponentType.contactorCoil, 'KM 线圈',
              groupId: _lastGroup('km'));
        case 'kmMain':
          _addComponent(SimComponentType.contactorMain, 'KM 主触点',
              groupId: _lastGroup('km'));
        case 'kmAuxNO':
          _addComponent(SimComponentType.contactorAuxNO, 'KM 辅助常开',
              groupId: _lastGroup('km'));
        case 'kmAuxNC':
          _addComponent(SimComponentType.contactorAuxNC, 'KM 辅助常闭',
              groupId: _lastGroup('km'));
        case 'frNc':
          _addComponent(SimComponentType.thermalNC, 'FR 常闭',
              groupId: _lastGroup('fr'));
        case 'ktNo':
          _addComponent(SimComponentType.timerNO, 'KT 延时常开',
              groupId: _lastGroup('kt'));
        case 'ktNc':
          _addComponent(SimComponentType.timerNC, 'KT 延时常闭',
              groupId: _lastGroup('kt'));
        case 'breaker1':
          _addComponent(SimComponentType.breaker, 'QF 断路器',
              variant: 1, on: true);
        case 'breaker2':
          _addComponent(SimComponentType.breaker, 'QF 断路器',
              variant: 2, on: true);
        case 'breaker3':
          _addComponent(SimComponentType.breaker, 'QF 断路器',
              variant: 3, on: true);
        default:
          final type = SimComponentType.values.byName(kind);
          _addComponent(type, simTypeName(type));
      }
      _applySolve();
    });
    _scheduleKtTimers();
  }

  void _deleteSelected() {
    final id = _selectedComponentId;
    if (id == null) {
      showSnack(context, '先在“移动元件”模式点选要删除的元件');
      return;
    }
    final comp = _components.where((c) => c.id == id).firstOrNull;
    if (comp == null) return;
    final terminalIds = comp.terminals.map((t) => t.id).toSet();
    _components = _components.where((c) => c.id != id).toList();
    _wires = _wires
        .where((w) => !terminalIds.contains(w.a) && !terminalIds.contains(w.b))
        .toList();
    _selectedComponentId = null;
    _refresh();
    showSnack(context, '已删除 ${comp.label} 及其导线');
  }

  // ---------------------------------------------------------- 界面

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final statusColor = _result.shortCircuit || _result.oscillating
        ? AppColors.danger
        : _powerOn
            ? AppColors.success
            : AppColors.textSecondary;
    return Scaffold(
      appBar: AppBar(title: Text(task?.title ?? '自由接线实验室')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (task != null)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.flag_outlined,
                            size: 18, color: AppColors.navy),
                        SizedBox(width: 6),
                        Text('任务目标',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(task.objective, style: const TextStyle(height: 1.55)),
                  ],
                ),
              ),
            ),
          if (_isFree) _buildPalette(),
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            clipBehavior: Clip.antiAlias,
            child: AnimatedBuilder(
              animation: _motorController,
              builder: (context, _) => SimCanvas(
                components: _components,
                wires: _wires,
                result: _result,
                canvasHeight: _canvasHeight,
                motorAngle: _motorController.value * 6.283185307179586,
                selectedTerminalId: _selectedTerminalId,
                selectedComponentId: _selectedComponentId,
                moveMode: _moveMode,
                onTerminalTap: _onTerminalTap,
                onWireTap: _onWireTap,
                onComponentTap: _onComponentTap,
                onButtonDown: _onButtonDown,
                onButtonUp: _onButtonUp,
                onComponentDrag: _onComponentDrag,
                onCanvasTap: () => setState(() {
                  _selectedTerminalId = null;
                  _selectedComponentId = null;
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              _moveMode
                  ? '移动模式：拖动元件布局，点选后可删除；切回接线模式再连线'
                  : _selectedTerminalId != null
                      ? '已选中端子，再点另一个端子完成连线（点同一端子取消）'
                      : '点两个端子连线 · 点导线删除 · 点开关/断路器拨动 · 按住按钮 · 双指缩放平移',
              style:
                  const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          // 状态栏
          Container(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: statusColor.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _result.shortCircuit
                      ? Icons.warning_amber_outlined
                      : Icons.monitor_heart_outlined,
                  size: 18,
                  color: statusColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _alert != null && !_result.shortCircuit
                        ? '$_alert\n${_result.messages.join('；')}'
                        : _result.messages.join('；'),
                    style: TextStyle(color: statusColor, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          // 主控制行
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                const Text('通电', style: TextStyle(fontWeight: FontWeight.w700)),
                Switch(
                  value: _powerOn,
                  activeTrackColor: AppColors.amber,
                  onChanged: _setPower,
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: _resetAll,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('重置'),
                ),
                if (task != null) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _runGrade,
                    icon: const Icon(Icons.fact_check_outlined, size: 18),
                    label: const Text('判分'),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (task != null)
                  OutlinedButton.icon(
                    onPressed: _showReference,
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('参考接法'),
                  ),
                OutlinedButton.icon(
                  onPressed: _resetProtection,
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: const Text('保护复位'),
                ),
                if (_hasThermal)
                  OutlinedButton.icon(
                    onPressed: _toggleThermalOverload,
                    icon: const Icon(Icons.thermostat_outlined, size: 18),
                    label: Text(_thermalTripped ? 'FR 复位' : '模拟 FR 过载'),
                  ),
                OutlinedButton.icon(
                  onPressed: () {
                    _wires = [];
                    _grade = null;
                    _refresh();
                  },
                  icon: const Icon(Icons.cable_outlined, size: 18),
                  label: const Text('清除导线'),
                ),
                if (_isFree) ...[
                  FilterChip(
                    label: const Text('移动元件'),
                    selected: _moveMode,
                    onSelected: (v) => setState(() => _moveMode = v),
                  ),
                  OutlinedButton.icon(
                    onPressed: _deleteSelected,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('删除选中元件'),
                  ),
                ],
              ],
            ),
          ),
          if (_grade != null) _buildGradeCard(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              '仿真为原理学习：实际作业须持证、断电验电，并按规程操作。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPalette() {
    const entries = <(String, String)>[
      ('单相电源', 'powerSingle'),
      ('三相电源', 'powerThree'),
      ('断路器1P', 'breaker1'),
      ('断路器2P', 'breaker2'),
      ('断路器3P', 'breaker3'),
      ('熔断器 FU', 'fuse'),
      ('单控开关', 'switchSingle'),
      ('双控开关', 'switchDouble'),
      ('按钮常开', 'buttonNO'),
      ('按钮常闭', 'buttonNC'),
      ('接触器整套 KM', 'kmSet'),
      ('KM 线圈', 'kmCoil'),
      ('KM 主触点', 'kmMain'),
      ('KM 辅助常开', 'kmAuxNO'),
      ('KM 辅助常闭', 'kmAuxNC'),
      ('热继整套 FR', 'frSet'),
      ('FR 常闭', 'frNc'),
      ('时间继电器整套 KT', 'ktSet'),
      ('KT 延时常开', 'ktNo'),
      ('KT 延时常闭', 'ktNc'),
      ('三相电机 M', 'motor'),
      ('灯泡 EL', 'lamp'),
      ('插座', 'socket'),
    ];
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('元件库（点按添加，整套元件同组联动；单独部件归入最近一组）',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, kind) in entries)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(label),
                    onPressed: () => _addFromPalette(kind),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradeCard() {
    final grade = _grade!;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  grade.passed ? Icons.verified_outlined : Icons.error_outline,
                  color: grade.passed ? AppColors.success : AppColors.danger,
                ),
                const SizedBox(width: 8),
                Text(
                  grade.passed
                      ? '判分通过（${grade.passedCount}/${grade.checks.length}）'
                      : '判分未通过（${grade.passedCount}/${grade.checks.length}）',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: grade.passed ? AppColors.success : AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final check in grade.checks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      check.passed
                          ? Icons.check_circle_outline
                          : Icons.cancel_outlined,
                      size: 18,
                      color:
                          check.passed ? AppColors.success : AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: '${check.title}：',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          TextSpan(text: check.reason),
                        ]),
                        style: const TextStyle(height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
