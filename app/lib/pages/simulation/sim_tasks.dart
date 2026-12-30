/// 电工通实操仿真 —— 任务定义与判分（纯 Dart）。
///
/// 判分方法：克隆用户接线，按真实操作序列（拨开关/按按钮/热继动作/
/// 时间继电器到时）逐步调用引擎求解并断言负载状态，另加关键回路
/// 结构检查（如开关控火线、保护器件串联、互锁触点已接入）。
/// 不比对导线清单本身，接法等效即可通过。
library;

import 'sim_engine.dart';
import 'sim_model.dart';

/// 单项判分检查。
class SimCheck {
  const SimCheck(this.title, this.passed, this.reason);
  final String title;
  final bool passed;
  final String reason;
}

class SimGradeResult {
  const SimGradeResult(this.checks);
  final List<SimCheck> checks;
  bool get passed => checks.every((c) => c.passed);
  int get passedCount => checks.where((c) => c.passed).length;
}

/// 仿真任务。
class SimTask {
  const SimTask({
    required this.id,
    required this.title,
    required this.summary,
    required this.objective,
    required this.canvasHeight,
    required this.buildComponents,
    required this.referenceWires,
    required this.referenceSteps,
    required this.grade,
  });

  final String id;
  final String title;
  final String summary;
  final String objective;
  final double canvasHeight;

  /// 预置元件（每次调用生成新实例，固定布局）。
  final List<SimComponent> Function() buildComponents;

  /// 参考连线：端子 id 对（`compId.key`）。
  final List<(String, String)> referenceWires;

  /// 参考接法文字步骤。
  final List<String> referenceSteps;

  /// 判分：入参为用户当前元件（含状态）与导线，内部克隆后模拟操作。
  final SimGradeResult Function(
      List<SimComponent> components, List<SimWire> wires) grade;
}

/// 画布逻辑宽度（所有任务统一，手机等比缩放）。
const double simCanvasWidth = 440;

// ------------------------------------------------------------ 判分工具

/// 判分场景运行器：克隆接线，逐步操作并求解，串联自锁记忆。
class _Scenario {
  _Scenario(List<SimComponent> components, List<SimWire> wires)
      : components = components.map((c) => c.copy()).toList(),
        wires = wires.map((w) => w.copy()).toList() {
    // 判分从断电复位态开始：保护复位、按钮松开、接触器释放。
    for (final c in this.components) {
      c.tripped = false;
      c.blown = false;
      c.timerElapsed = false;
      if (c.isButton) c.on = false;
    }
  }

  final List<SimComponent> components;
  final List<SimWire> wires;
  Set<String> _energized = {};
  SimResult? _last;

  SimComponent comp(String id) => components.firstWhere((c) => c.id == id);

  SimResult solve({bool powerOn = true}) {
    final result = SimEngine.solve(components, wires,
        powerOn: powerOn, previousEnergized: _energized);
    _energized = result.energizedGroups;
    _last = result;
    // 保护动作回写，后续步骤保持跳闸/熔断状态（与真实一致）。
    for (final id in result.newlyTripped) {
      comp(id).tripped = true;
    }
    for (final id in result.newlyBlown) {
      comp(id).blown = true;
    }
    return result;
  }

  SimResult get last => _last ?? solve();

  bool lampOn(String id) => last.lampOn[id] ?? false;
  MotorState motor(String id) => last.motorState[id] ?? MotorState.off;
  bool coilOn(String id) => last.coilEnergized[id] ?? false;
  bool get shorted => last.shortCircuit;

  /// 端子是否有火线电位（查开关控火线等）。
  bool terminalLive(String terminalId) => last.isLive(terminalId);

  /// 元件两端子是否都已接线（结构检查用）。
  bool bothTerminalsWired(String compId) {
    final c = comp(compId);
    return c.terminals
        .every((t) => wires.any((w) => w.a == t.id || w.b == t.id));
  }
}

SimCheck _check(String title, bool ok, String okReason, String failReason) =>
    SimCheck(title, ok, ok ? okReason : failReason);

// ------------------------------------------------------------ 元件布局助手

SimComponent _c(
  SimComponentType type,
  String id,
  String label,
  double x,
  double y, {
  String? groupId,
  int variant = 0,
  bool flipped = false,
  bool on = false,
}) =>
    createComponent(type,
        id: id,
        label: label,
        x: x,
        y: y,
        groupId: groupId,
        variant: variant,
        flipped: flipped,
        on: on);

/// 电机任务主回路公共布局：电源/QF/KM主触点/FR主回路/电机。
List<SimComponent> _motorMain({
  required bool withReverseMain,
}) {
  return [
    _c(SimComponentType.powerThree, 'power', '三相电源', 8, 12),
    _c(SimComponentType.breaker, 'qf', 'QF 断路器', 140, 20, variant: 3, on: true),
    _c(SimComponentType.contactorMain, 'kmMain', 'KM 主触点', 272, 20,
        groupId: 'km'),
    if (withReverseMain)
      _c(SimComponentType.contactorMain, 'km2Main', 'KM2 主触点', 272, 122,
          groupId: 'km2'),
    _c(SimComponentType.thermalMain, 'frMain', 'FR 热继电器',
        withReverseMain ? 140 : 272, withReverseMain ? 122 : 122,
        groupId: 'fr'),
    _c(SimComponentType.motor, 'motor', 'M 电机', withReverseMain ? 144 : 276,
        224),
  ];
}

const _motorMainWires = <(String, String)>[
  ('power.L1', 'qf.in1'),
  ('power.L2', 'qf.in2'),
  ('power.L3', 'qf.in3'),
  ('qf.out1', 'kmMain.in1'),
  ('qf.out2', 'kmMain.in2'),
  ('qf.out3', 'kmMain.in3'),
  ('kmMain.out1', 'frMain.in1'),
  ('kmMain.out2', 'frMain.in2'),
  ('kmMain.out3', 'frMain.in3'),
  ('frMain.out1', 'motor.U'),
  ('frMain.out2', 'motor.V'),
  ('frMain.out3', 'motor.W'),
  ('power.PE', 'motor.PE'),
];

// ------------------------------------------------------------ 任务 1 单控灯

final _taskSingleLamp = SimTask(
  id: 'single-lamp',
  title: '单控开关控制照明灯',
  summary: '火线经断路器、开关进灯，零线直达灯座。',
  objective: '完成接线后通电：拨动单控开关 S 应能开/关灯 EL；开关必须控制火线；'
      '断路器 QF 应串联在回路中起保护作用。操作：点端子连线，点导线删除，'
      '点开关拨动，合上通电开关后试灯。',
  canvasHeight: 380,
  buildComponents: () => [
    _c(SimComponentType.powerSingle, 'power', '电源', 14, 130),
    _c(SimComponentType.breaker, 'qf', 'QF 断路器', 150, 138,
        variant: 1, on: true),
    _c(SimComponentType.switchSingle, 's', 'S 单控开关', 238, 146),
    _c(SimComponentType.lamp, 'el', 'EL 灯', 344, 140),
  ],
  referenceWires: const [
    ('power.L', 'qf.in1'),
    ('qf.out1', 's.in'),
    ('s.out', 'el.a'),
    ('el.b', 'power.N'),
  ],
  referenceSteps: const [
    '火线 L 接断路器 QF 进线端',
    'QF 出线接单控开关 S 进线端',
    'S 出线接灯 EL 一端（灯座中心触点）',
    '零线 N 直达灯 EL 另一端（螺口）',
    '通电后拨动 S 验证开/关灯',
  ],
  grade: (components, wires) {
    final sc = _Scenario(components, wires);
    sc.comp('qf').on = true;
    sc.comp('s').on = false;
    sc.solve();
    final offLamp = sc.lampOn('el');
    final lampLiveWhenOff = sc.terminalLive('el.a') || sc.terminalLive('el.b');
    sc.comp('s').on = true;
    sc.solve();
    final onLamp = sc.lampOn('el');
    final shorted = sc.shorted;
    sc.comp('qf').on = false;
    sc.solve();
    final qfCuts = !sc.lampOn('el');
    return SimGradeResult([
      _check('开关开灯', onLamp && !shorted, '合上 S 灯点亮',
          '合上 S 灯不亮或发生短路，检查 L→QF→S→EL→N 回路是否接通'),
      _check('开关关灯', !offLamp, '断开 S 灯熄灭', '断开 S 灯仍亮，开关未串联在灯回路中'),
      _check('开关控制火线', !lampLiveWhenOff, '关灯时灯两端无火线电位',
          '关灯时灯端仍带火线：开关接在了零线侧，必须改控火线'),
      _check('断路器串联保护', qfCuts, '断开 QF 灯熄灭，QF 在回路中', '断开 QF 灯仍亮，QF 被旁路或未接入回路'),
    ]);
  },
);

// ------------------------------------------------------------ 任务 2 双控灯

final _taskDoubleLamp = SimTask(
  id: 'double-lamp',
  title: '双控开关两地控制一灯',
  summary: '两个双控开关任意一处都能开灯、关灯。',
  objective: '用双控开关 S1、S2 实现两地控制：任意拨动一个开关，灯 EL 状态都应翻转。'
      '注意每个双控开关有 1 个公共端和 a/b 两个触点端。',
  canvasHeight: 460,
  buildComponents: () => [
    _c(SimComponentType.powerSingle, 'power', '电源', 14, 120),
    _c(SimComponentType.breaker, 'qf', 'QF 断路器', 132, 128,
        variant: 1, on: true),
    _c(SimComponentType.switchDouble, 's1', 'S1 双控', 214, 120),
    _c(SimComponentType.switchDouble, 's2', 'S2 双控', 330, 120, flipped: true),
    _c(SimComponentType.lamp, 'el', 'EL 灯', 344, 280),
  ]..firstWhere((c) => c.id == 's2').position = 1,
  referenceWires: const [
    ('power.L', 'qf.in1'),
    ('qf.out1', 's1.com'),
    ('s1.a', 's2.a'),
    ('s1.b', 's2.b'),
    ('s2.com', 'el.a'),
    ('el.b', 'power.N'),
  ],
  referenceSteps: const [
    '火线 L 经 QF 接 S1 公共端',
    'S1 的 a、b 两触点端与 S2 的 a、b 一一对应连接（两根联络线）',
    'S2 公共端出线接灯 EL 一端',
    '零线 N 直达灯 EL 另一端',
    '分别拨动 S1、S2 验证均可通断',
  ],
  grade: (components, wires) {
    final sc = _Scenario(components, wires);
    sc.comp('qf').on = true;
    final states = <bool>[];
    var anyShort = false;
    for (final p1 in [0, 1]) {
      for (final p2 in [0, 1]) {
        sc.comp('s1').position = p1;
        sc.comp('s2').position = p2;
        sc.solve();
        states.add(sc.lampOn('el'));
        anyShort = anyShort || sc.shorted;
      }
    }
    // states 顺序: (0,0)(0,1)(1,0)(1,1)，正确双控应为 亮灭灭亮 或 灭亮亮灭。
    final patternOk = states[0] == states[3] &&
        states[1] == states[2] &&
        states[0] != states[1];
    sc.comp('qf').on = false;
    sc.comp('s1').position = 0;
    sc.comp('s2').position = 0;
    sc.solve();
    final qfCuts = !sc.lampOn('el');
    return SimGradeResult([
      _check('两地均可通断', patternOk && !anyShort, '四种开关组合下灯亮灭交替，任一处拨动都翻转',
          '四种组合亮灭不符合双控规律：检查公共端与 a/b 联络线是否对应'),
      _check('断路器串联保护', qfCuts, '断开 QF 灯熄灭', 'QF 未串联在回路中'),
      _check('无短路', !anyShort, '各组合均无短路', '某组合出现短路，检查联络线是否接错'),
    ]);
  },
);

// ------------------------------------------------------------ 任务 3 电机点动

final _taskJog = SimTask(
  id: 'motor-jog',
  title: '三相电机点动控制',
  summary: '按住启动按钮电机转，松手即停。',
  objective: '接主回路（三相电源→QF→KM 主触点→FR→电机）和控制回路'
      '（QF 出线取一相→FR 常闭→启动按钮 SB→KM 线圈→N）。'
      '按住 SB 电机应正转，松开应停转；FR 过载动作应停转。',
  canvasHeight: 500,
  buildComponents: () => [
    ..._motorMain(withReverseMain: false),
    _c(SimComponentType.thermalNC, 'frNc', 'FR 常闭', 16, 392, groupId: 'fr'),
    _c(SimComponentType.buttonNO, 'sb', 'SB 启动', 140, 388),
    _c(SimComponentType.contactorCoil, 'kmCoil', 'KM 线圈', 264, 388,
        groupId: 'km'),
  ],
  referenceWires: const [
    ..._motorMainWires,
    ('qf.out1', 'frNc.in'),
    ('frNc.out', 'sb.in'),
    ('sb.out', 'kmCoil.A1'),
    ('kmCoil.A2', 'power.N'),
  ],
  referenceSteps: const [
    '主回路：L1/L2/L3 → QF → KM 主触点 1/3/5 进、2/4/6 出 → FR 主回路 → 电机 U/V/W，PE 接电机外壳',
    '控制回路：QF 出线取一相（L1）接 FR 常闭 95',
    'FR 常闭 96 接启动按钮 SB 一端',
    'SB 另一端接 KM 线圈 A1，A2 接零线 N',
    '通电后按住 SB 试转，松开停转',
  ],
  grade: (components, wires) {
    final sc = _Scenario(components, wires);
    sc.comp('qf').on = true;
    sc.solve();
    final idleOff = sc.motor('motor') == MotorState.off;
    sc.comp('sb').on = true;
    sc.solve();
    final jogRun = sc.motor('motor') == MotorState.forward;
    final shorted = sc.shorted;
    sc.comp('frMain').tripped = true; // 模拟过载
    sc.solve();
    final frStops = sc.motor('motor') == MotorState.off;
    sc.comp('frMain').tripped = false;
    sc.comp('sb').on = false;
    sc.solve();
    final releaseStops = sc.motor('motor') == MotorState.off;
    return SimGradeResult([
      _check('按住启动电机正转', jogRun && !shorted, '按住 SB，KM 吸合电机正转',
          '按住 SB 电机不正转：检查主回路相序与控制回路是否接通'),
      _check('松开按钮停转（点动）', releaseStops && idleOff, '松开 SB 后 KM 释放电机停转',
          '松开 SB 电机仍转：点动回路不应有自锁，或线圈被旁路供电'),
      _check(
          '热继电器过载保护', frStops, 'FR 动作后电机停转', 'FR 动作电机仍转：FR 常闭未串入控制回路或主回路未过 FR'),
    ]);
  },
);

// ------------------------------------------------------------ 任务 4 自锁启保停

final _taskSelfLock = SimTask(
  id: 'motor-self-lock',
  title: '电机自锁启保停',
  summary: '启动按钮并联 KM 辅助常开，松手保持运行；停止按钮断开保持。',
  objective: '在点动基础上实现启保停：按启动 SB1 后松手电机保持正转（自锁），'
      '按停止 SB2 停转，FR 过载停转。关键：KM 辅助常开触点并联在启动按钮两端。',
  canvasHeight: 590,
  buildComponents: () => [
    ..._motorMain(withReverseMain: false),
    _c(SimComponentType.thermalNC, 'frNc', 'FR 常闭', 16, 392, groupId: 'fr'),
    _c(SimComponentType.buttonNC, 'sbStop', 'SB2 停止', 128, 388),
    _c(SimComponentType.buttonNO, 'sbStart', 'SB1 启动', 240, 388),
    _c(SimComponentType.contactorCoil, 'kmCoil', 'KM 线圈', 336, 388,
        groupId: 'km'),
    _c(SimComponentType.contactorAuxNO, 'kmAux', 'KM 辅助常开', 240, 492,
        groupId: 'km'),
  ],
  referenceWires: const [
    ..._motorMainWires,
    ('qf.out1', 'frNc.in'),
    ('frNc.out', 'sbStop.in'),
    ('sbStop.out', 'sbStart.in'),
    ('sbStart.out', 'kmCoil.A1'),
    ('kmCoil.A2', 'power.N'),
    ('sbStart.in', 'kmAux.in'),
    ('kmAux.out', 'sbStart.out'),
  ],
  referenceSteps: const [
    '主回路同点动：L1/L2/L3 → QF → KM 主触点 → FR → 电机 U/V/W，PE 接外壳',
    '控制回路：QF 出线一相 → FR 常闭 95-96 → 停止按钮 SB2（常闭）',
    'SB2 出线接启动按钮 SB1（常开），SB1 出线接 KM 线圈 A1，A2 接 N',
    'KM 辅助常开 13-14 并联在 SB1 两端（自锁触点）',
    '通电：按 SB1 松手保持，按 SB2 停止',
  ],
  grade: (components, wires) {
    final sc = _Scenario(components, wires);
    sc.comp('qf').on = true;
    sc.solve();
    final idleOff = sc.motor('motor') == MotorState.off;
    sc.comp('sbStart').on = true;
    sc.solve();
    final startRun = sc.motor('motor') == MotorState.forward;
    final shorted = sc.shorted;
    sc.comp('sbStart').on = false;
    sc.solve();
    final selfLock = sc.motor('motor') == MotorState.forward;
    sc.comp('sbStop').on = true;
    sc.solve();
    final stopWorks = sc.motor('motor') == MotorState.off;
    sc.comp('sbStop').on = false;
    sc.solve();
    final staysOff = sc.motor('motor') == MotorState.off;
    // 重新启动后模拟 FR 过载。
    sc.comp('sbStart').on = true;
    sc.solve();
    sc.comp('sbStart').on = false;
    sc.solve();
    sc.comp('frMain').tripped = true;
    sc.solve();
    final frStops = sc.motor('motor') == MotorState.off;
    final auxWired = sc.bothTerminalsWired('kmAux');
    return SimGradeResult([
      _check('启动正转', startRun && idleOff && !shorted, '按 SB1 电机正转，启动前静止',
          '按 SB1 电机不正转或未启动先转，检查主/控回路'),
      _check('自锁保持', selfLock && auxWired, '松开 SB1 后 KM 辅助常开自锁保持运行',
          '松开 SB1 即停：KM 辅助常开未并联在启动按钮两端'),
      _check('停止按钮有效', stopWorks && staysOff, '按 SB2 停转，松开后不自行重启',
          'SB2 不能停转或松开自启：停止常闭未串入控制回路'),
      _check('热继电器过载保护', frStops, 'FR 动作后停转', 'FR 动作电机仍转：FR 常闭未串入控制回路'),
    ]);
  },
);

// ------------------------------------------------------------ 任务 5 正反转

final _taskReverse = SimTask(
  id: 'motor-reverse',
  title: '电机正反转（电气互锁）',
  summary: 'KM1/KM2 交换两相相序，常闭辅助触点互锁防相间短路。',
  objective: 'KM1 正转、KM2 反转（主回路任意两相对调），各自自锁；'
      'KM1、KM2 常闭辅助触点分别串入对方线圈回路互锁：'
      '正转时按反转按钮不得短路、不得直接反转，须先按停止。',
  canvasHeight: 780,
  buildComponents: () => [
    _c(SimComponentType.powerThree, 'power', '三相电源', 8, 12),
    _c(SimComponentType.breaker, 'qf', 'QF 断路器', 140, 20, variant: 3, on: true),
    _c(SimComponentType.contactorMain, 'kmMain', 'KM1 主触点', 272, 20,
        groupId: 'km'),
    _c(SimComponentType.contactorMain, 'km2Main', 'KM2 主触点', 272, 122,
        groupId: 'km2'),
    _c(SimComponentType.thermalMain, 'frMain', 'FR 热继电器', 140, 122,
        groupId: 'fr'),
    _c(SimComponentType.motor, 'motor', 'M 电机', 144, 224),
    // 控制回路：公共段 + 正转支路 + 反转支路 + 自锁触点行
    _c(SimComponentType.thermalNC, 'frNc', 'FR 常闭', 16, 372, groupId: 'fr'),
    _c(SimComponentType.buttonNC, 'sbStop', 'SB 停止', 128, 368),
    _c(SimComponentType.buttonNO, 'sbFwd', 'SB1 正转', 16, 472),
    _c(SimComponentType.contactorAuxNC, 'km2Nc', 'KM2 常闭互锁', 128, 474,
        groupId: 'km2'),
    _c(SimComponentType.contactorCoil, 'kmCoil', 'KM1 线圈', 240, 470,
        groupId: 'km'),
    _c(SimComponentType.buttonNO, 'sbRev', 'SB2 反转', 16, 576),
    _c(SimComponentType.contactorAuxNC, 'kmNc', 'KM1 常闭互锁', 128, 578,
        groupId: 'km'),
    _c(SimComponentType.contactorCoil, 'km2Coil', 'KM2 线圈', 240, 574,
        groupId: 'km2'),
    _c(SimComponentType.contactorAuxNO, 'kmAux', 'KM1 自锁常开', 16, 680,
        groupId: 'km'),
    _c(SimComponentType.contactorAuxNO, 'km2Aux', 'KM2 自锁常开', 160, 680,
        groupId: 'km2'),
  ],
  referenceWires: const [
    ('power.L1', 'qf.in1'),
    ('power.L2', 'qf.in2'),
    ('power.L3', 'qf.in3'),
    ('qf.out1', 'kmMain.in1'),
    ('qf.out2', 'kmMain.in2'),
    ('qf.out3', 'kmMain.in3'),
    ('qf.out1', 'km2Main.in1'),
    ('qf.out2', 'km2Main.in2'),
    ('qf.out3', 'km2Main.in3'),
    // KM1 直通，KM2 交换 L1/L2 两相后并接 FR 输入。
    ('kmMain.out1', 'frMain.in1'),
    ('kmMain.out2', 'frMain.in2'),
    ('kmMain.out3', 'frMain.in3'),
    ('km2Main.out1', 'frMain.in2'),
    ('km2Main.out2', 'frMain.in1'),
    ('km2Main.out3', 'frMain.in3'),
    ('frMain.out1', 'motor.U'),
    ('frMain.out2', 'motor.V'),
    ('frMain.out3', 'motor.W'),
    ('power.PE', 'motor.PE'),
    // 控制回路
    ('qf.out1', 'frNc.in'),
    ('frNc.out', 'sbStop.in'),
    ('sbStop.out', 'sbFwd.in'),
    ('sbFwd.out', 'km2Nc.in'),
    ('km2Nc.out', 'kmCoil.A1'),
    ('kmCoil.A2', 'power.N'),
    ('sbStop.out', 'sbRev.in'),
    ('sbRev.out', 'kmNc.in'),
    ('kmNc.out', 'km2Coil.A1'),
    ('km2Coil.A2', 'power.N'),
    ('sbFwd.in', 'kmAux.in'),
    ('kmAux.out', 'sbFwd.out'),
    ('sbRev.in', 'km2Aux.in'),
    ('km2Aux.out', 'sbRev.out'),
  ],
  referenceSteps: const [
    '主回路：QF 出线同时进 KM1、KM2 主触点 1/3/5',
    'KM1 出线 2/4/6 直通 FR 输入；KM2 出线任意两相对调（如 2→FR 的 V、4→FR 的 U、6→W）后并接',
    'FR 出线接电机 U/V/W，PE 接外壳',
    '控制公共段：QF 一相 → FR 常闭 → 停止按钮 SB（常闭）',
    '正转支路：SB1 → KM2 常闭辅助（互锁）→ KM1 线圈 → N；KM1 常开辅助并联 SB1 自锁',
    '反转支路：SB2 → KM1 常闭辅助（互锁）→ KM2 线圈 → N；KM2 常开辅助并联 SB2 自锁',
  ],
  grade: (components, wires) {
    final sc = _Scenario(components, wires);
    sc.comp('qf').on = true;
    sc.solve();
    sc.comp('sbFwd').on = true;
    sc.solve();
    final fwdRun = sc.motor('motor') == MotorState.forward;
    sc.comp('sbFwd').on = false;
    sc.solve();
    final fwdLock = sc.motor('motor') == MotorState.forward;
    // 正转中按反转：互锁应阻止 KM2 吸合且不短路。
    sc.comp('sbRev').on = true;
    sc.solve();
    final interlock1 = !sc.shorted && sc.motor('motor') == MotorState.forward;
    sc.comp('sbRev').on = false;
    sc.comp('sbStop').on = true;
    sc.solve();
    final stopped = sc.motor('motor') == MotorState.off;
    sc.comp('sbStop').on = false;
    sc.comp('sbRev').on = true;
    sc.solve();
    final revRun = sc.motor('motor') == MotorState.reverse;
    sc.comp('sbRev').on = false;
    sc.solve();
    final revLock = sc.motor('motor') == MotorState.reverse;
    sc.comp('sbFwd').on = true;
    sc.solve();
    final interlock2 = !sc.shorted && sc.motor('motor') == MotorState.reverse;
    sc.comp('sbFwd').on = false;
    sc.comp('sbStop').on = true;
    sc.solve();
    final finalStop = sc.motor('motor') == MotorState.off;
    return SimGradeResult([
      _check('正转自锁', fwdRun && fwdLock, '按 SB1 正转并自锁保持',
          '正转或自锁失败：检查 KM1 主/控回路与自锁触点'),
      _check('反转自锁（相序对调）', revRun && revLock, '停稳后按 SB2 反转并自锁保持',
          '反转失败：KM2 主回路须任意两相对调后并接电机'),
      _check('电气互锁', interlock1 && interlock2, '运行中按反向按钮不短路、不直接换向',
          '运行中按反向按钮出现短路或直接换向：KM1/KM2 常闭辅助触点未互串入对方线圈回路'),
      _check(
          '停止有效', stopped && finalStop, '按停止按钮可靠停转', '停止按钮不能停转：常闭停止未串入控制公共段'),
    ]);
  },
);

// ------------------------------------------------------------ 任务 6 星三角（控制回路）

final _taskStarDelta = SimTask(
  id: 'star-delta-control',
  title: '星三角降压启动（控制回路）',
  summary: 'KM 主接触器 + KMY 星形 + KMΔ 三角形，KT 延时切换，星角互锁。',
  objective: '只接控制回路（主回路省略）：按启动后 KM 与 KMY 吸合（星形启动），'
      '时间继电器 KT 延时到时（仿真约 3 秒）后 KMY 释放、KMΔ 吸合（三角运行），'
      'KM 始终保持；KMY/KMΔ 常闭触点互锁，不得同时吸合；按停止全部释放。',
  canvasHeight: 620,
  buildComponents: () => [
    _c(SimComponentType.powerSingle, 'power', '控制电源', 14, 16),
    _c(SimComponentType.breaker, 'qf', 'QF 断路器', 150, 24, variant: 1, on: true),
    _c(SimComponentType.thermalNC, 'frNc', 'FR 常闭', 252, 36, groupId: 'fr'),
    _c(SimComponentType.buttonNC, 'sbStop', 'SB2 停止', 16, 150),
    _c(SimComponentType.buttonNO, 'sbStart', 'SB1 启动', 128, 150),
    _c(SimComponentType.contactorCoil, 'kmCoil', 'KM 主线圈', 240, 148,
        groupId: 'km'),
    _c(SimComponentType.contactorAuxNO, 'kmAux', 'KM 自锁常开', 128, 252,
        groupId: 'km'),
    _c(SimComponentType.timerCoil, 'ktCoil', 'KT 时间继电器', 240, 250,
        groupId: 'kt'),
    _c(SimComponentType.timerNC, 'ktNc', 'KT 延时常闭', 16, 372, groupId: 'kt'),
    _c(SimComponentType.contactorAuxNC, 'kmdNc', 'KMΔ 常闭互锁', 128, 372,
        groupId: 'kmd'),
    _c(SimComponentType.contactorCoil, 'kmyCoil', 'KMY 星形线圈', 240, 370,
        groupId: 'kmy'),
    _c(SimComponentType.timerNO, 'ktNo', 'KT 延时常开', 16, 494, groupId: 'kt'),
    _c(SimComponentType.contactorAuxNC, 'kmyNc', 'KMY 常闭互锁', 128, 494,
        groupId: 'kmy'),
    _c(SimComponentType.contactorCoil, 'kmdCoil', 'KMΔ 三角线圈', 240, 492,
        groupId: 'kmd'),
  ],
  referenceWires: const [
    ('power.L', 'qf.in1'),
    ('qf.out1', 'frNc.in'),
    ('frNc.out', 'sbStop.in'),
    ('sbStop.out', 'sbStart.in'),
    ('sbStart.out', 'kmCoil.A1'),
    ('kmCoil.A2', 'power.N'),
    ('sbStart.in', 'kmAux.in'),
    ('kmAux.out', 'sbStart.out'),
    ('sbStart.out', 'ktCoil.A1'),
    ('ktCoil.A2', 'power.N'),
    ('sbStart.out', 'ktNc.in'),
    ('ktNc.out', 'kmdNc.in'),
    ('kmdNc.out', 'kmyCoil.A1'),
    ('kmyCoil.A2', 'power.N'),
    ('sbStart.out', 'ktNo.in'),
    ('ktNo.out', 'kmyNc.in'),
    ('kmyNc.out', 'kmdCoil.A1'),
    ('kmdCoil.A2', 'power.N'),
  ],
  referenceSteps: const [
    '控制电源 L 经 QF、FR 常闭、停止按钮 SB2 到启动按钮 SB1',
    'SB1 出线接 KM 主线圈 A1，A2 接 N；KM 常开辅助并联 SB1 自锁',
    'KT 时间继电器线圈与 KM 线圈并联（同时得电计时）',
    '星形支路：SB1 出线节点 → KT 延时常闭 → KMΔ 常闭互锁 → KMY 线圈 → N',
    '三角支路：SB1 出线节点 → KT 延时常开 → KMY 常闭互锁 → KMΔ 线圈 → N',
    '通电按 SB1：KM+KMY 吸合，约 3 秒后切换为 KM+KMΔ',
  ],
  grade: (components, wires) {
    final sc = _Scenario(components, wires);
    sc.comp('qf').on = true;
    sc.solve();
    final idleOff =
        !sc.coilOn('kmCoil') && !sc.coilOn('kmyCoil') && !sc.coilOn('kmdCoil');
    sc.comp('sbStart').on = true;
    sc.solve();
    final starPhase = sc.coilOn('kmCoil') &&
        sc.coilOn('kmyCoil') &&
        !sc.coilOn('kmdCoil') &&
        !sc.shorted;
    sc.comp('sbStart').on = false;
    sc.solve();
    final selfLock = sc.coilOn('kmCoil') && sc.coilOn('kmyCoil');
    // KT 延时到时。
    for (final c in sc.components) {
      if (c.groupId == 'kt') c.timerElapsed = true;
    }
    sc.solve();
    final deltaPhase = sc.coilOn('kmCoil') &&
        !sc.coilOn('kmyCoil') &&
        sc.coilOn('kmdCoil') &&
        !sc.shorted;
    final interlockWired =
        sc.bothTerminalsWired('kmdNc') && sc.bothTerminalsWired('kmyNc');
    sc.comp('sbStop').on = true;
    for (final c in sc.components) {
      if (c.groupId == 'kt') c.timerElapsed = false;
    }
    sc.solve();
    final stopAll =
        !sc.coilOn('kmCoil') && !sc.coilOn('kmyCoil') && !sc.coilOn('kmdCoil');
    return SimGradeResult([
      _check('星形启动', starPhase && idleOff, '按 SB1 后 KM+KMY 吸合、KMΔ 不吸合',
          '启动阶段吸合组合不对：检查 KT 延时常闭的星形支路'),
      _check('自锁保持', selfLock, '松开 SB1 后 KM 自锁保持', '松开 SB1 即释放：KM 常开辅助未并联启动按钮'),
      _check('延时切换三角', deltaPhase, 'KT 到时后 KMY 释放、KMΔ 吸合、KM 保持',
          'KT 到时未正确切换：检查 KT 延时常开的三角支路'),
      _check('星角互锁触点接入', interlockWired, 'KMY/KMΔ 常闭互锁触点均已串入对方支路',
          '互锁常闭触点未接入：星角同时吸合会造成主回路短路'),
      _check('停止全部释放', stopAll, '按 SB2 后全部线圈释放', '停止后仍有线圈吸合：停止常闭未串入公共段'),
    ]);
  },
);

/// 全部任务（任务列表入口）。
final List<SimTask> simTasks = [
  _taskSingleLamp,
  _taskDoubleLamp,
  _taskJog,
  _taskSelfLock,
  _taskReverse,
  _taskStarDelta,
];

/// 由参考连线生成导线列表（一键显示参考接法/自测用）。
List<SimWire> referenceWireList(SimTask task) => [
      for (var i = 0; i < task.referenceWires.length; i++)
        SimWire(
            id: 'ref$i',
            a: task.referenceWires[i].$1,
            b: task.referenceWires[i].$2),
    ];
