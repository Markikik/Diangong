import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'articles_page.dart';
import 'practical_page.dart';
import 'simulation/simulation_home_page.dart';

/// 学习 Tab：实操接线大卡 + 电工计算（合并一页）+ 元件宝典简版 + 学习方法。
/// 每张卡均为真实可用功能，不放未实现入口。
class LearnPage extends StatelessWidget {
  const LearnPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学习')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => pushPage(
                  context, Routes.simulation, const SimulationHomePage()),
              child: const Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Icon(Icons.precision_manufacturing_outlined,
                        color: AppColors.amber, size: 40),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('工业电路仿真接线',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800)),
                          SizedBox(height: 5),
                          Text(
                            '动手接线练习：按图接线、通电验证（适用低压电工为主）',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
          const SectionHeader(title: '实操学习'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 104,
              children: [
                _card(
                  context,
                  icon: Icons.cable_outlined,
                  title: '接线练习',
                  subtitle: '仿真接线动手练（低压为主）',
                  onTap: () => pushPage(
                      context, Routes.simulation, const SimulationHomePage()),
                ),
                _card(
                  context,
                  icon: Icons.electrical_services_outlined,
                  title: '低压实操',
                  subtitle: '低压回路仿真练习（低压电工）',
                  onTap: () => pushPage(
                      context, Routes.simulation, const SimulationHomePage()),
                ),
                _card(
                  context,
                  icon: Icons.home_outlined,
                  title: '家用电路',
                  subtitle: '照明、插座、漏保接线',
                  onTap: () => pushPage(
                      context, Routes.practical, const PracticalPage()),
                ),
                _card(
                  context,
                  icon: Icons.account_tree_outlined,
                  title: '原理图',
                  subtitle: '${practicalTopics.length} 张接线原理图与步骤',
                  onTap: () => pushPage(
                      context, Routes.practical, const PracticalPage()),
                ),
                _card(
                  context,
                  icon: Icons.bolt_outlined,
                  title: '高压实操',
                  subtitle: '倒闸操作 · 安全用具 · 验电接地',
                  onTap: () => pushPage(
                      context, Routes.highVoltage, const HighVoltagePage()),
                ),
                _card(
                  context,
                  icon: Icons.memory_outlined,
                  title: '元件宝典',
                  subtitle: '常用元件用途与选型要点',
                  onTap: () => pushPage(
                      context, Routes.components, const ComponentsPage()),
                ),
              ],
            ),
          ),
          const SectionHeader(title: '计算工具'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.calculate_outlined,
                    title: '电工计算',
                    subtitle: '欧姆定律 · 功率 · 线径估算',
                    onTap: () => pushPage(
                        context, Routes.calculator, const CalculatorPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.settings_outlined,
                    title: '电机计算',
                    subtitle: '额定电流 · 转速估算',
                    onTap: () => pushPage(context, Routes.calculator,
                        const CalculatorPage(initialSection: 'motor')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.lightbulb_outline,
                    title: '实用指南',
                    subtitle: '备考规划与刷题方法文章',
                    onTap: () => pushPage(
                        context, Routes.articles, const ArticlesPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.timer_outlined,
                    title: '考试倒计时',
                    subtitle: '设置考试日期安排节奏',
                    onTap: () => pushPage(
                        context, Routes.countdown, const CountdownPage()),
                  ),
                ),
              ],
            ),
          ),
          const CountdownCard(),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.navy, size: 28),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 元件宝典（简版）：自写常用元件用途与选型要点。
class ComponentsPage extends StatelessWidget {
  const ComponentsPage({super.key});

  static const _items = <(String, String, String)>[
    (
      '断路器（QF）',
      '回路过载与短路保护，故障时自动切断电源。',
      '选型：额定电流按负载电流的 1.1~1.25 倍左右选取且不大于导线载流量；照明回路常用 C 型脱扣，电机回路常用 D 型；分断能力须大于安装点预期短路电流。'
    ),
    (
      '漏电保护器（RCD）',
      '检测剩余电流，漏电时快速跳闸防触电。',
      '选型：家用插座/潮湿场所额定漏电动作电流一般 30mA；额定电流不小于回路负载；每月按试验按钮验证；不能替代过载短路保护（或选带保护的漏保开关）。'
    ),
    (
      '交流接触器（KM）',
      '频繁通断主回路，控制电机等负载启停。',
      '选型：主触点额定电流按负载（电机按额定电流并考虑启动冲击）选取；线圈电压与控制电源一致（常用 AC220V/380V）；正反转须双重互锁。'
    ),
    (
      '热继电器（FR）',
      '电机过载保护，利用双金属片受热弯曲动作。',
      '选型：整定电流调到电机额定电流附近（一般 0.95~1.05 倍）；与接触器配套安装；动作后查明过载原因再复位。'
    ),
    (
      '电流互感器（CT）',
      '把大电流按变比变换为小电流供仪表/保护测量。',
      '选型：一次额定电流略大于负载电流，二次常用 5A；准确级按计量/保护用途选；运行中二次侧严禁开路，拆表前先短接。'
    ),
    (
      '万用表',
      '测量电压、电流、电阻与通断，电工最常用仪表。',
      '使用：测前选对档位量程，先大后小；测电阻须断电；测电流串联、测电压并联；验电先在已知带电处验证表计正常。'
    ),
    (
      '熔断器（FU）',
      '短路保护，熔体熔断切断故障回路。',
      '选型：熔体额定电流按负载选取，电机回路须躲过启动电流；更换时规格不得随意加大；装在火线侧。'
    ),
    (
      '中间继电器（KA）',
      '信号传递与触点扩展，隔离控制回路。',
      '选型：线圈电压与控制电源一致；触点容量满足被控回路电流；触点数量按逻辑需要预留。'
    ),
    (
      '时间继电器（KT）',
      '延时通断，用于星三角启动、顺序控制等。',
      '选型：分通电延时/断电延时，按工艺选；延时范围覆盖所需时间并留裕量；注意线圈电压与触点容量。'
    ),
    (
      '电能表',
      '计量用电量，分直接接入与经 CT 接入两种。',
      '选型：直接表电流规格覆盖负载；大电流经 CT 接入并核对变比倍率；接线注意进出线与相序，接反影响计量。'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('元件宝典')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('常用元件的用途与选型要点，配合实操接线一起看。',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          for (final item in _items)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: ExpansionTile(
                leading:
                    const Icon(Icons.memory_outlined, color: AppColors.navy),
                title: Text(item.$1,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('用途：${item.$2}', style: const TextStyle(height: 1.6)),
                  const SizedBox(height: 8),
                  Text(item.$3, style: const TextStyle(height: 1.6)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 电工计算（合并一页）：欧姆定律、单相/三相功率、电机额定电流与转速、导线截面估算。
/// 公式均为电工常用公式；线径为估算值，注明仅供参考。
class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key, this.initialSection = ''});

  /// 'motor' 时打开后滚动到电机计算区（电机计算入口）。
  final String initialSection;

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  final _motorSectionKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.initialSection == 'motor') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _motorSectionKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx,
              duration: const Duration(milliseconds: 350));
        }
      });
    }
  }

  // 欧姆定律
  final _ohmV = TextEditingController();
  final _ohmI = TextEditingController();
  final _ohmR = TextEditingController();
  String _ohmResult = '';
  // 功率
  final _powU = TextEditingController(text: '220');
  final _powI = TextEditingController();
  final _powCos = TextEditingController(text: '0.9');
  bool _threePhase = false;
  String _powResult = '';
  // 电机
  final _motorP = TextEditingController();
  final _motorU = TextEditingController(text: '380');
  final _motorCos = TextEditingController(text: '0.85');
  final _motorEta = TextEditingController(text: '0.9');
  int _poles = 4;
  final _motorSlip = TextEditingController(text: '3');
  String _motorResult = '';
  // 线径
  final _wireI = TextEditingController();
  bool _copper = true;
  String _wireResult = '';

  @override
  void dispose() {
    for (final c in [
      _ohmV,
      _ohmI,
      _ohmR,
      _powU,
      _powI,
      _powCos,
      _motorP,
      _motorU,
      _motorCos,
      _motorEta,
      _motorSlip,
      _wireI,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim());

  String _fmt(double v) =>
      v >= 100 ? v.toStringAsFixed(1) : v.toStringAsFixed(2);

  void _calcOhm() {
    final v = _num(_ohmV), i = _num(_ohmI), r = _num(_ohmR);
    final filled = [v, i, r].where((e) => e != null).length;
    setState(() {
      if (filled != 2 || [v, i, r].any((e) => e != null && e <= 0)) {
        _ohmResult = '请填写电压/电流/电阻中的任意两项（均须大于 0）。';
        return;
      }
      final vv = v ?? i! * r!;
      final ii = i ?? v! / r!;
      final rr = r ?? v! / i!;
      _ohmResult =
          '电压 U = ${_fmt(vv)} V · 电流 I = ${_fmt(ii)} A · 电阻 R = ${_fmt(rr)} Ω\n功率 P = U×I = ${_fmt(vv * ii)} W';
    });
  }

  void _calcPower() {
    final u = _num(_powU), i = _num(_powI), cos = _num(_powCos);
    setState(() {
      if (u == null || i == null || cos == null || u <= 0 || i <= 0) {
        _powResult = '请填写电压与电流（均须大于 0）。';
        return;
      }
      if (cos <= 0 || cos > 1) {
        _powResult = '功率因数 cosφ 须在 0~1 之间。';
        return;
      }
      final p = (_threePhase ? math.sqrt(3) : 1) * u * i * cos;
      _powResult = _threePhase
          ? '三相功率 P = √3×U线×I线×cosφ = ${_fmt(p)} W（${_fmt(p / 1000)} kW）'
          : '单相功率 P = U×I×cosφ = ${_fmt(p)} W（${_fmt(p / 1000)} kW）';
    });
  }

  void _calcMotor() {
    final p = _num(_motorP),
        u = _num(_motorU),
        cos = _num(_motorCos),
        eta = _num(_motorEta),
        slip = _num(_motorSlip);
    setState(() {
      if (p == null || u == null || p <= 0 || u <= 0) {
        _motorResult = '请填写电机额定功率（kW）与电压（V），均须大于 0。';
        return;
      }
      if (cos == null ||
          eta == null ||
          cos <= 0 ||
          cos > 1 ||
          eta <= 0 ||
          eta > 1) {
        _motorResult = '功率因数与效率须在 0~1 之间。';
        return;
      }
      if (slip == null || slip < 0 || slip >= 100) {
        _motorResult = '转差率须在 0~100% 之间。';
        return;
      }
      final current = p * 1000 / (math.sqrt(3) * u * cos * eta);
      final sync = 60 * 50 / (_poles / 2); // n0 = 60f/p（p 为极对数）
      final speed = sync * (1 - slip / 100);
      _motorResult = '额定电流估算 I = P/(√3·U·cosφ·η) ≈ ${_fmt(current)} A\n'
          '同步转速 n0 = 60f/p = ${sync.round()} r/min（$_poles 极，50Hz）\n'
          '额定转速估算 n ≈ n0×(1−s) ≈ ${speed.round()} r/min（转差率 $slip%）';
    });
  }

  void _calcWire() {
    final i = _num(_wireI);
    // 铜芯导线明敷参考载流量（估算口径，实际受敷设方式/环境温度影响）
    const sizes = [
      1.5,
      2.5,
      4.0,
      6.0,
      10.0,
      16.0,
      25.0,
      35.0,
      50.0,
      70.0,
      95.0
    ];
    const ampacity = [
      15.0,
      22.0,
      30.0,
      40.0,
      55.0,
      75.0,
      105.0,
      135.0,
      170.0,
      215.0,
      260.0
    ];
    setState(() {
      if (i == null || i <= 0) {
        _wireResult = '请填写负载电流（A，须大于 0）。';
        return;
      }
      final factor = _copper ? 1.0 : 0.78; // 铝芯载流量约为铜芯 0.78 倍估算
      for (var k = 0; k < sizes.length; k++) {
        if (ampacity[k] * factor >= i) {
          _wireResult =
              '建议截面：${sizes[k]} mm²（${_copper ? '铜芯' : '铝芯'}，参考载流量约 ${_fmt(ampacity[k] * factor)} A）\n'
              '估算仅供参考：实际选型须按敷设方式、环境温度、压降与保护配合校验，并留余量。';
          return;
        }
      }
      _wireResult = '电流较大，超出本表估算范围（95 mm²），请按规范查表选型或分回路供电。';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('电工计算')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _section(
            title: '欧姆定律（U = I×R）',
            hint: '填写任意两项，算出第三项与功率。',
            fields: [
              _field(_ohmV, '电压 U（V）'),
              _field(_ohmI, '电流 I（A）'),
              _field(_ohmR, '电阻 R（Ω）'),
            ],
            result: _ohmResult,
            onCalc: _calcOhm,
          ),
          _section(
            title: '功率计算',
            hint: '单相 P=U·I·cosφ；三相 P=√3·U线·I线·cosφ。',
            fields: [
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('单相'),
                    selected: !_threePhase,
                    onSelected: (_) => setState(() => _threePhase = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('三相'),
                    selected: _threePhase,
                    onSelected: (_) => setState(() => _threePhase = true),
                  ),
                ],
              ),
              _field(_powU, _threePhase ? '线电压 U（V）' : '电压 U（V）'),
              _field(_powI, _threePhase ? '线电流 I（A）' : '电流 I（A）'),
              _field(_powCos, '功率因数 cosφ（0~1）'),
            ],
            result: _powResult,
            onCalc: _calcPower,
          ),
          _section(
            key: _motorSectionKey,
            title: '电机计算',
            hint: '三相电机额定电流估算与转速（50Hz）。',
            fields: [
              _field(_motorP, '额定功率 P（kW）'),
              _field(_motorU, '额定电压 U（V）'),
              _field(_motorCos, '功率因数 cosφ（0~1）'),
              _field(_motorEta, '效率 η（0~1）'),
              Row(
                children: [
                  const Text('极数：'),
                  const SizedBox(width: 8),
                  for (final poles in const [2, 4, 6, 8])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('$poles 极'),
                        selected: _poles == poles,
                        onSelected: (_) => setState(() => _poles = poles),
                      ),
                    ),
                ],
              ),
              _field(_motorSlip, '转差率 s（%）'),
            ],
            result: _motorResult,
            onCalc: _calcMotor,
          ),
          _section(
            title: '导线截面估算',
            hint: '按负载电流估算截面，估算仅供参考。',
            fields: [
              _field(_wireI, '负载电流 I（A）'),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('铜芯'),
                    selected: _copper,
                    onSelected: (_) => setState(() => _copper = true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('铝芯'),
                    selected: !_copper,
                    onSelected: (_) => setState(() => _copper = false),
                  ),
                ],
              ),
            ],
            result: _wireResult,
            onCalc: _calcWire,
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Widget _section({
    Key? key,
    required String title,
    required String hint,
    required List<Widget> fields,
    required String result,
    required VoidCallback onCalc,
  }) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(hint,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                for (final field in fields) field,
                FilledButton(onPressed: onCalc, child: const Text('计算')),
                if (result.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(result, style: const TextStyle(height: 1.6)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 高压实操自学页：倒闸操作流程、安全用具、验电接地步骤（自写真实内容）。
/// 明确标注自学用途，不做假仿真；实际操作须持证并按工作票与规程执行。
class HighVoltagePage extends StatelessWidget {
  const HighVoltagePage({super.key});

  static const _sections = <(String, IconData, List<String>)>[
    (
      '倒闸操作基本原则',
      Icons.swap_horiz_outlined,
      [
        '倒闸操作必须根据值班调度员或值班负责人的命令执行，填写操作票，一人操作、一人监护。',
        '操作前核对设备名称、编号与位置，操作中严格执行唱票复诵，操作后检查设备状态。',
        '严禁带负荷拉、合隔离开关；严禁带接地线（接地刀闸）合闸；严禁带电挂（合）接地线（接地刀闸）。',
        '停电顺序：先断开断路器，再拉开负荷侧隔离开关，最后拉开电源侧隔离开关；送电顺序与之相反。',
      ],
    ),
    (
      '停电操作流程（自学要点）',
      Icons.power_settings_new_outlined,
      [
        '接受命令、填写并审核操作票，准备合格的安全用具。',
        '断开断路器，检查确在分闸位置。',
        '拉开负荷侧隔离开关，再拉开电源侧隔离开关，检查确在分闸位置。',
        '在停电设备上验电，确认无电压后装设接地线（或合上接地刀闸）。',
        '装设遮栏、悬挂「禁止合闸，有人工作」等标示牌。',
        '办理工作许可手续后，方可开始检修工作。',
      ],
    ),
    (
      '送电操作流程（自学要点）',
      Icons.play_circle_outline,
      [
        '检修工作结束，人员撤离，拆除遮栏与标示牌。',
        '拆除接地线（或拉开接地刀闸），清点无遗漏。',
        '合上电源侧隔离开关，再合上负荷侧隔离开关。',
        '合上断路器送电，检查电压、电流指示正常。',
        '向调度/值班负责人汇报操作完成。',
      ],
    ),
    (
      '验电与装设接地线',
      Icons.fact_check_outlined,
      [
        '验电须使用相应电压等级、合格的验电器，验电前先在带电设备上试验验电器良好。',
        '验电顺序：先高压后低压，先上层后下层；对停电设备的各相分别验电。',
        '验明无电压后立即装设接地线：先接接地端，后接导体端；拆除时顺序相反。',
        '接地线应使用多股软裸铜线，截面不小于 25mm²，连接牢固、接触良好。',
        '装设接地线须戴绝缘手套，并有人监护；接地线装设位置应与带电部分保持安全距离。',
      ],
    ),
    (
      '常用安全用具与检查',
      Icons.health_and_safety_outlined,
      [
        '绝缘手套、绝缘靴：使用前检查无破损漏气，按规定周期（一般 6 个月）做预防性试验。',
        '验电器：与电压等级相符，试验合格在有效期内，使用前自检/在带电体上验证。',
        '绝缘杆：表面清洁干燥，无裂纹，按周期试验；雨天室外操作使用带防雨罩的绝缘杆。',
        '接地线：软铜线无断股，线夹完好，编号与存放位置对应。',
        '安全帽、安全带：外观完好在有效期内，高处作业系好安全带并挂在牢固构件上。',
        '标示牌与遮栏：按工作地点正确悬挂/装设，防止误入带电间隔。',
      ],
    ),
    (
      '安全距离（无遮栏带电部分至工作人员）',
      Icons.straighten_outlined,
      [
        '10kV 及以下：0.70m。',
        '35kV：1.00m。',
        '110kV：1.50m。',
        '工作中正常活动范围与带电设备的安全距离另有规定，实际以现行电力安全工作规程为准。',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('高压实操')),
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
                    '以下为高压实操自学要点，不能替代现场规程。实际倒闸、验电、接地操作须由持证人员按工作票与电力安全工作规程执行。',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          for (final section in _sections) ...[
            SectionHeader(title: section.$1),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (var i = 0; i < section.$3.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                            bottom: i == section.$3.length - 1 ? 0 : 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: AppColors.navy,
                              foregroundColor: AppColors.amber,
                              child: Text('${i + 1}',
                                  style: const TextStyle(fontSize: 11)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(section.$3[i],
                                  style: const TextStyle(height: 1.55)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
