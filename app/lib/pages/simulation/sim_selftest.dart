/// 电工通实操仿真 —— 纯 Dart 逻辑自测（引擎求解 + 任务判分）。
///
/// 运行（在 app 目录下）：
///   ~/workspace/tools/flutter/bin/dart lib/pages/simulation/sim_selftest.dart
/// 全部通过退出码 0，任一失败退出码 1。
library;

import 'dart:io';

import 'sim_engine.dart';
import 'sim_model.dart';
import 'sim_tasks.dart';

int _passed = 0;
int _failed = 0;

void check(String name, bool ok, [String detail = '']) {
  if (ok) {
    _passed++;
    stdout.writeln('PASS  $name');
  } else {
    _failed++;
    stdout.writeln('FAIL  $name${detail.isEmpty ? '' : ' —— $detail'}');
  }
}

SimComponent comp(List<SimComponent> list, String id) =>
    list.firstWhere((c) => c.id == id);

List<SimWire> wiresOf(List<(String, String)> pairs) => [
      for (var i = 0; i < pairs.length; i++)
        SimWire(id: 'w$i', a: pairs[i].$1, b: pairs[i].$2),
    ];

void main() {
  // ---- 1. 全部任务：参考接法判分应全部通过 ----
  for (final task in simTasks) {
    final result = task.grade(task.buildComponents(), referenceWireList(task));
    check(
        '任务「${task.title}」参考接法判分通过',
        result.passed,
        result.checks
            .where((c) => !c.passed)
            .map((c) => '${c.title}:${c.reason}')
            .join('；'));
  }

  // ---- 2. 全部任务：无接线判分应不通过（判分不是写死通过）----
  for (final task in simTasks) {
    final result = task.grade(task.buildComponents(), const []);
    check('任务「${task.title}」空接线判分不通过', !result.passed);
  }

  // ---- 3. 单控灯引擎：开关通断 ----
  {
    final task = simTasks.firstWhere((t) => t.id == 'single-lamp');
    final comps = task.buildComponents();
    final wires = referenceWireList(task);
    comp(comps, 's').on = false;
    var r = SimEngine.solve(comps, wires, powerOn: true);
    check('单控灯：开关断开灯灭', r.lampOn['el'] == false);
    comp(comps, 's').on = true;
    r = SimEngine.solve(comps, wires, powerOn: true);
    check('单控灯：开关闭合灯亮', r.lampOn['el'] == true && !r.shortCircuit);
    r = SimEngine.solve(comps, wires, powerOn: false);
    check('单控灯：未通电灯灭', r.lampOn['el'] == false);
  }

  // ---- 4. 短路跳闸：L-N 无负载直连（经 QF）----
  {
    final comps = [
      createComponent(SimComponentType.powerSingle,
          id: 'power', label: '电源', x: 0, y: 0),
      createComponent(SimComponentType.breaker,
          id: 'qf', label: 'QF', x: 0, y: 0, variant: 1, on: true),
      createComponent(SimComponentType.lamp, id: 'el', label: 'EL', x: 0, y: 0),
    ];
    final wires = wiresOf(const [
      ('power.L', 'qf.in1'),
      ('qf.out1', 'power.N'), // 短路
      ('qf.out1', 'el.a'),
      ('el.b', 'power.N'),
    ]);
    final r = SimEngine.solve(comps, wires, powerOn: true);
    check('短路：检出 L-N 短路', r.shortCircuit, r.messages.join());
    check('短路：断路器跳闸', r.newlyTripped.contains('qf'));
    check('短路：跳闸后灯灭', r.lampOn['el'] == false);
  }

  // ---- 5. 短路熔断：熔断器熔断；无保护短路全断电 ----
  {
    final comps = [
      createComponent(SimComponentType.powerSingle,
          id: 'power', label: '电源', x: 0, y: 0),
      createComponent(SimComponentType.fuse, id: 'fu', label: 'FU', x: 0, y: 0),
    ];
    final wires = wiresOf(const [
      ('power.L', 'fu.in'),
      ('fu.out', 'power.N'),
    ]);
    final r = SimEngine.solve(comps, wires, powerOn: true);
    check('短路：熔断器熔断', r.shortCircuit && r.newlyBlown.contains('fu'));

    final comps2 = [
      createComponent(SimComponentType.powerSingle,
          id: 'power', label: '电源', x: 0, y: 0),
      createComponent(SimComponentType.lamp, id: 'el', label: 'EL', x: 0, y: 0),
    ];
    final wires2 = wiresOf(const [
      ('power.L', 'power.N'),
      ('power.L', 'el.a'),
      ('el.b', 'power.N'),
    ]);
    final r2 = SimEngine.solve(comps2, wires2, powerOn: true);
    check('短路：无保护时灯不得电', r2.shortCircuit && r2.lampOn['el'] == false);
  }

  // ---- 6. 自锁保持：按启动→松手保持→按停止→释放（引擎级序列）----
  {
    final task = simTasks.firstWhere((t) => t.id == 'motor-self-lock');
    final comps = task.buildComponents();
    final wires = referenceWireList(task);
    var prev = <String>{};
    SimResult step() {
      final r =
          SimEngine.solve(comps, wires, powerOn: true, previousEnergized: prev);
      prev = r.energizedGroups;
      return r;
    }

    var r = step();
    check('自锁：初始停转', r.motorState['motor'] == MotorState.off);
    comp(comps, 'sbStart').on = true;
    r = step();
    check('自锁：按启动正转', r.motorState['motor'] == MotorState.forward);
    comp(comps, 'sbStart').on = false;
    r = step();
    check('自锁：松手保持正转', r.motorState['motor'] == MotorState.forward);
    comp(comps, 'sbStop').on = true;
    r = step();
    check('自锁：按停止停转', r.motorState['motor'] == MotorState.off);
    comp(comps, 'sbStop').on = false;
    r = step();
    check('自锁：松停止不自启', r.motorState['motor'] == MotorState.off);
    // FR 过载模拟
    comp(comps, 'sbStart').on = true;
    step();
    comp(comps, 'sbStart').on = false;
    step();
    comp(comps, 'frMain').tripped = true;
    r = step();
    check('自锁：FR 过载动作停转', r.motorState['motor'] == MotorState.off);
  }

  // ---- 7. 正反转互锁：正转中按反转不短路；去掉互锁则短路跳闸 ----
  {
    final task = simTasks.firstWhere((t) => t.id == 'motor-reverse');
    final comps = task.buildComponents();
    final wires = referenceWireList(task);
    var prev = <String>{};
    SimResult step() {
      final r =
          SimEngine.solve(comps, wires, powerOn: true, previousEnergized: prev);
      prev = r.energizedGroups;
      return r;
    }

    comp(comps, 'sbFwd').on = true;
    var r = step();
    check('正反转：正转运行', r.motorState['motor'] == MotorState.forward);
    comp(comps, 'sbFwd').on = false;
    step();
    comp(comps, 'sbRev').on = true;
    r = step();
    check(
        '正反转：互锁阻止直接反转且不短路',
        !r.shortCircuit && r.motorState['motor'] == MotorState.forward,
        r.messages.join());
    comp(comps, 'sbRev').on = false;
    comp(comps, 'sbStop').on = true;
    step();
    comp(comps, 'sbStop').on = false;
    comp(comps, 'sbRev').on = true;
    r = step();
    check('正反转：停稳后反转运行', r.motorState['motor'] == MotorState.reverse);

    // 反例：旁路互锁触点（直接短接 KM1 常闭互锁两端）后正转中按反转应短路。
    final comps2 = task.buildComponents();
    final wires2 = [
      ...referenceWireList(task),
      const SimWire(id: 'bypass', a: 'kmNc.in', b: 'kmNc.out'),
      const SimWire(id: 'bypass2', a: 'km2Nc.in', b: 'km2Nc.out'),
    ];
    var prev2 = <String>{};
    SimResult step2() {
      final rr = SimEngine.solve(comps2, wires2,
          powerOn: true, previousEnergized: prev2);
      prev2 = rr.energizedGroups;
      return rr;
    }

    comp(comps2, 'sbFwd').on = true;
    step2();
    comp(comps2, 'sbFwd').on = false;
    step2();
    comp(comps2, 'sbRev').on = true;
    final r2 = step2();
    check('正反转：无互锁时双吸合相间短路跳闸',
        r2.shortCircuit && r2.newlyTripped.contains('qf'), r2.messages.join());
  }

  // ---- 8. 星三角：KT 到时切换 ----
  {
    final task = simTasks.firstWhere((t) => t.id == 'star-delta-control');
    final comps = task.buildComponents();
    final wires = referenceWireList(task);
    var prev = <String>{};
    SimResult step() {
      final r =
          SimEngine.solve(comps, wires, powerOn: true, previousEnergized: prev);
      prev = r.energizedGroups;
      return r;
    }

    comp(comps, 'sbStart').on = true;
    var r = step();
    check(
        '星三角：星形启动 KM+KMY 吸合',
        r.coilEnergized['kmCoil'] == true &&
            r.coilEnergized['kmyCoil'] == true &&
            r.coilEnergized['kmdCoil'] == false);
    comp(comps, 'sbStart').on = false;
    step();
    for (final c in comps) {
      if (c.groupId == 'kt') c.timerElapsed = true;
    }
    r = step();
    check(
        '星三角：KT 到时切三角 KM+KMΔ 吸合',
        r.coilEnergized['kmCoil'] == true &&
            r.coilEnergized['kmyCoil'] == false &&
            r.coilEnergized['kmdCoil'] == true);
  }

  // ---- 9. 振荡检测：线圈串自身常闭触点 ----
  {
    final comps = [
      createComponent(SimComponentType.powerSingle,
          id: 'power', label: '电源', x: 0, y: 0),
      createComponent(SimComponentType.contactorCoil,
          id: 'coil', label: 'KM 线圈', x: 0, y: 0, groupId: 'km'),
      createComponent(SimComponentType.contactorAuxNC,
          id: 'nc', label: 'KM 常闭', x: 0, y: 0, groupId: 'km'),
    ];
    final wires = wiresOf(const [
      ('power.L', 'nc.in'),
      ('nc.out', 'coil.A1'),
      ('coil.A2', 'power.N'),
    ]);
    final r = SimEngine.solve(comps, wires, powerOn: true);
    check('振荡：线圈串自身常闭被检出且不死循环',
        r.oscillating && r.iterations <= SimEngine.maxIterations);
  }

  // ---- 10. 插座得电与缺相 ----
  {
    final comps = [
      createComponent(SimComponentType.powerSingle,
          id: 'power', label: '电源', x: 0, y: 0),
      createComponent(SimComponentType.socket,
          id: 'sock', label: '插座', x: 0, y: 0),
    ];
    final wires = wiresOf(const [
      ('power.L', 'sock.L'),
      ('power.N', 'sock.N'),
      ('power.PE', 'sock.PE'),
    ]);
    final r = SimEngine.solve(comps, wires, powerOn: true);
    check('插座：左零右火正确得电', r.socketLive['sock'] == true);
  }

  stdout.writeln('---');
  stdout.writeln('自测结果：通过 $_passed，失败 $_failed');
  if (_failed > 0) exit(1);
}
