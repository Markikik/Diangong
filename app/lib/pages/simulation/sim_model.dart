/// 电工通实操仿真 —— 元件模型（纯 Dart，不依赖 Flutter，可独立自测）。
///
/// 统一属性：元件类型、端子（id/名称/相对位置）、状态
/// （通断 on、双控位置 position、跳闸 tripped、熔断 blown、延时到时 timerElapsed）。
/// 接触器/热继电器/时间继电器拆成线圈、主触点、辅助触点等部件，
/// 同一 [SimComponent.groupId] 的部件联动（线圈得电 → 全部触点动作），
/// 与真实原理图画法一致。所有元件图形均自绘，不使用任何竞品素材。
library;

/// 元件类型。
enum SimComponentType {
  powerSingle, // 单相电源 L/N/PE
  powerThree, // 三相电源 L1/L2/L3/N/PE
  breaker, // 断路器 QF（variant = 极数 1/2/3）
  fuse, // 熔断器 FU
  switchSingle, // 单控开关
  switchDouble, // 双控开关（公共端 + 两个触点端）
  buttonNO, // 按钮 SB 常开（启动）
  buttonNC, // 按钮 SB 常闭（停止）
  contactorCoil, // 接触器 KM 线圈 A1/A2
  contactorMain, // 接触器 KM 主触点 1-2/3-4/5-6
  contactorAuxNO, // 接触器 KM 辅助常开 13-14
  contactorAuxNC, // 接触器 KM 辅助常闭 21-22
  thermalMain, // 热继电器 FR 主回路
  thermalNC, // 热继电器 FR 常闭 95-96
  timerCoil, // 时间继电器 KT 线圈
  timerNO, // 时间继电器 KT 延时常开
  timerNC, // 时间继电器 KT 延时常闭
  motor, // 三相电机 M（U/V/W/PE）
  lamp, // 灯泡 EL
  socket, // 插座 L/N/PE
}

/// 画布逻辑坐标点（纯 Dart 版 Offset）。
class SimPoint {
  const SimPoint(this.x, this.y);
  final double x;
  final double y;
}

/// 端子：全局 id 形如 `compId.key`，(dx,dy) 为相对元件左上角的位置。
class SimTerminal {
  const SimTerminal({
    required this.componentId,
    required this.key,
    required this.name,
    required this.dx,
    required this.dy,
  });

  final String componentId;
  final String key;
  final String name;
  final double dx;
  final double dy;

  String get id => '$componentId.$key';
}

/// 导线：连接两个端子 id。
class SimWire {
  const SimWire({required this.id, required this.a, required this.b});
  final String id;
  final String a;
  final String b;

  SimWire copy() => SimWire(id: id, a: a, b: b);

  bool touches(String terminalId) => a == terminalId || b == terminalId;

  @override
  String toString() => '$a — $b';
}

/// 元件实例。
class SimComponent {
  SimComponent({
    required this.id,
    required this.type,
    required this.label,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.terminals,
    this.groupId,
    this.variant = 0,
    this.flipped = false,
    this.on = false,
    this.position = 0,
    this.tripped = false,
    this.blown = false,
    this.timerElapsed = false,
  });

  final String id;
  final SimComponentType type;

  /// 显示名，如 `QF 断路器`、`KM1 线圈`。
  String label;

  /// 画布逻辑坐标（左上角）与尺寸，自由模式可拖动改 x/y。
  double x;
  double y;
  final double w;
  final double h;

  final List<SimTerminal> terminals;

  /// 接触器/热继/时间继电器部件分组；null 表示独立元件。
  final String? groupId;

  /// 断路器极数等变体参数。
  final int variant;

  /// 双控开关镜像（公共端在右），便于两地控制布局。
  final bool flipped;

  /// 状态：开关/断路器闭合、按钮按下（常闭按钮按下即断开）。
  bool on;

  /// 双控开关位置：0 接通触点 a，1 接通触点 b。
  int position;

  /// 断路器/热继电器跳闸（过载模拟或短路保护动作）。
  bool tripped;

  /// 熔断器熔断。
  bool blown;

  /// 时间继电器延时到时（线圈持续得电达到延时后由 UI 置位）。
  bool timerElapsed;

  SimTerminal terminal(String key) => terminals.firstWhere((t) => t.key == key,
      orElse: () => throw StateError('元件 $id 无端子 $key'));

  SimPoint terminalPos(SimTerminal t) => SimPoint(x + t.dx, y + t.dy);

  bool get isPower =>
      type == SimComponentType.powerSingle ||
      type == SimComponentType.powerThree;

  /// 可手动拨动/按压的元件（画布点按操作）。
  bool get isOperable => switch (type) {
        SimComponentType.breaker ||
        SimComponentType.switchSingle ||
        SimComponentType.switchDouble ||
        SimComponentType.buttonNO ||
        SimComponentType.buttonNC =>
          true,
        _ => false,
      };

  bool get isButton =>
      type == SimComponentType.buttonNO || type == SimComponentType.buttonNC;

  SimComponent copy() => SimComponent(
        id: id,
        type: type,
        label: label,
        x: x,
        y: y,
        w: w,
        h: h,
        terminals: terminals,
        groupId: groupId,
        variant: variant,
        flipped: flipped,
        on: on,
        position: position,
        tripped: tripped,
        blown: blown,
        timerElapsed: timerElapsed,
      );
}

/// 端子模板快捷构造。
SimTerminal _t(String comp, String key, String name, double dx, double dy) =>
    SimTerminal(componentId: comp, key: key, name: name, dx: dx, dy: dy);

/// 元件工厂：按类型生成尺寸与端子布局（端子间距 ≥24 逻辑单位，保证触控热区）。
SimComponent createComponent(
  SimComponentType type, {
  required String id,
  required String label,
  required double x,
  required double y,
  String? groupId,
  int variant = 0,
  bool flipped = false,
  bool on = false,
}) {
  late final double w;
  late final double h;
  late final List<SimTerminal> terminals;

  List<SimTerminal> threePole() => [
        _t(id, 'in1', '1', 18, 0),
        _t(id, 'in2', '3', 52, 0),
        _t(id, 'in3', '5', 86, 0),
        _t(id, 'out1', '2', 18, 76),
        _t(id, 'out2', '4', 52, 76),
        _t(id, 'out3', '6', 86, 76),
      ];

  switch (type) {
    case SimComponentType.powerSingle:
      w = 92;
      h = 96;
      terminals = [
        _t(id, 'L', 'L', 92, 20),
        _t(id, 'N', 'N', 92, 48),
        _t(id, 'PE', 'PE', 92, 76),
      ];
    case SimComponentType.powerThree:
      w = 92;
      h = 132;
      terminals = [
        _t(id, 'L1', 'L1', 92, 16),
        _t(id, 'L2', 'L2', 92, 40),
        _t(id, 'L3', 'L3', 92, 64),
        _t(id, 'N', 'N', 92, 88),
        _t(id, 'PE', 'PE', 92, 112),
      ];
    case SimComponentType.breaker:
      final poles = variant == 0 ? 1 : variant;
      h = 76;
      if (poles == 3) {
        w = 104;
        terminals = threePole();
      } else if (poles == 2) {
        w = 76;
        terminals = [
          _t(id, 'in1', 'L进', 20, 0),
          _t(id, 'in2', 'N进', 56, 0),
          _t(id, 'out1', 'L出', 20, 76),
          _t(id, 'out2', 'N出', 56, 76),
        ];
      } else {
        w = 56;
        terminals = [
          _t(id, 'in1', '进', 28, 0),
          _t(id, 'out1', '出', 28, 76),
        ];
      }
      variant = poles;
    case SimComponentType.fuse:
      w = 56;
      h = 72;
      terminals = [
        _t(id, 'in', '进', 28, 0),
        _t(id, 'out', '出', 28, 72),
      ];
    case SimComponentType.switchSingle:
      w = 72;
      h = 60;
      terminals = [
        _t(id, 'in', '进', 0, 30),
        _t(id, 'out', '出', 72, 30),
      ];
    case SimComponentType.switchDouble:
      w = 84;
      h = 76;
      terminals = flipped
          ? [
              _t(id, 'com', '公共', 84, 38),
              _t(id, 'a', 'a', 0, 18),
              _t(id, 'b', 'b', 0, 58),
            ]
          : [
              _t(id, 'com', '公共', 0, 38),
              _t(id, 'a', 'a', 84, 18),
              _t(id, 'b', 'b', 84, 58),
            ];
    case SimComponentType.buttonNO:
    case SimComponentType.buttonNC:
      w = 72;
      h = 60;
      terminals = [
        _t(id, 'in', '1', 0, 30),
        _t(id, 'out', '2', 72, 30),
      ];
    case SimComponentType.contactorCoil:
    case SimComponentType.timerCoil:
      w = 84;
      h = 64;
      terminals = [
        _t(id, 'A1', 'A1', 0, 32),
        _t(id, 'A2', 'A2', 84, 32),
      ];
    case SimComponentType.contactorMain:
    case SimComponentType.thermalMain:
      w = 104;
      h = 76;
      terminals = threePole();
    case SimComponentType.contactorAuxNO:
    case SimComponentType.timerNO:
      w = 72;
      h = 56;
      terminals = [
        _t(id, 'in', '13', 0, 28),
        _t(id, 'out', '14', 72, 28),
      ];
    case SimComponentType.contactorAuxNC:
    case SimComponentType.timerNC:
      w = 72;
      h = 56;
      terminals = [
        _t(id, 'in', '21', 0, 28),
        _t(id, 'out', '22', 72, 28),
      ];
    case SimComponentType.thermalNC:
      w = 72;
      h = 56;
      terminals = [
        _t(id, 'in', '95', 0, 28),
        _t(id, 'out', '96', 72, 28),
      ];
    case SimComponentType.motor:
      w = 96;
      h = 96;
      terminals = [
        _t(id, 'U', 'U', 18, 0),
        _t(id, 'V', 'V', 48, 0),
        _t(id, 'W', 'W', 78, 0),
        _t(id, 'PE', 'PE', 96, 72),
      ];
    case SimComponentType.lamp:
      w = 72;
      h = 72;
      terminals = [
        _t(id, 'a', 'a', 0, 36),
        _t(id, 'b', 'b', 72, 36),
      ];
    case SimComponentType.socket:
      w = 84;
      h = 84;
      terminals = [
        _t(id, 'L', 'L', 0, 22),
        _t(id, 'N', 'N', 0, 50),
        _t(id, 'PE', 'PE', 0, 74),
      ];
  }

  return SimComponent(
    id: id,
    type: type,
    label: label,
    x: x,
    y: y,
    w: w,
    h: h,
    terminals: terminals,
    groupId: groupId,
    variant: variant,
    flipped: flipped,
    on: on,
  );
}

/// 元件类型中文名（自由模式元件库用）。
String simTypeName(SimComponentType type) => switch (type) {
      SimComponentType.powerSingle => '单相电源',
      SimComponentType.powerThree => '三相电源',
      SimComponentType.breaker => '断路器 QF',
      SimComponentType.fuse => '熔断器 FU',
      SimComponentType.switchSingle => '单控开关',
      SimComponentType.switchDouble => '双控开关',
      SimComponentType.buttonNO => '按钮 SB 常开',
      SimComponentType.buttonNC => '按钮 SB 常闭',
      SimComponentType.contactorCoil => 'KM 线圈',
      SimComponentType.contactorMain => 'KM 主触点',
      SimComponentType.contactorAuxNO => 'KM 辅助常开',
      SimComponentType.contactorAuxNC => 'KM 辅助常闭',
      SimComponentType.thermalMain => 'FR 主回路',
      SimComponentType.thermalNC => 'FR 常闭 95-96',
      SimComponentType.timerCoil => 'KT 线圈',
      SimComponentType.timerNO => 'KT 延时常开',
      SimComponentType.timerNC => 'KT 延时常闭',
      SimComponentType.motor => '三相电机 M',
      SimComponentType.lamp => '灯泡 EL',
      SimComponentType.socket => '插座',
    };
