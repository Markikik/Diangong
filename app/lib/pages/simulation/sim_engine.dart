/// 电工通实操仿真 —— 通电求解引擎（纯 Dart，不依赖 Flutter）。
///
/// 求解方法（真实图连通性求解，不写死结果）：
/// 1. 导电图 = 用户导线 + 元件内部导通边（闭合开关/触点/断路器等，
///    随元件状态变化）。负载（灯、线圈、电机绕组）不是导电边，
///    否则 L 经灯到 N 会被误判短路。
/// 2. 电源端子注入电位标签（L/L1/L2/L3/N/PE），沿导电图传播到每个端子。
/// 3. 负载得电判定：灯/线圈两端一端为火线、另一端为 N 或另一相；
///    电机 U/V/W 电位为 L1/L2/L3 的排列时运行，相序决定正/反转。
/// 4. 接触器线圈得电 → 触点动作 → 改变导电图 → 重新求解，迭代至稳定。
///    初始吸合状态取上一轮结果（自锁保持的物理记忆）；
///    迭代上限 + 状态重复检测防振荡（如线圈串自身常闭触点会抖动）。
/// 5. 短路检测：同一导电连通域内出现两个不同电源电位（L-N、相间、
///    L-PE 等）即短路；域内有闭合的断路器/熔断器则其跳闸/熔断并断电
///    后重新求解，无保护则全回路断电并告警。
library;

import 'sim_model.dart';

enum MotorState { off, forward, reverse, singlePhase }

extension MotorStateLabel on MotorState {
  String get label => switch (this) {
        MotorState.off => '停转',
        MotorState.forward => '正转运行',
        MotorState.reverse => '反转运行',
        MotorState.singlePhase => '缺相（不转）',
      };
}

/// 一次求解结果。
class SimResult {
  const SimResult({
    required this.potentials,
    required this.energizedGroups,
    required this.lampOn,
    required this.motorState,
    required this.socketLive,
    required this.coilEnergized,
    required this.shortCircuit,
    required this.shortDescription,
    required this.newlyTripped,
    required this.newlyBlown,
    required this.oscillating,
    required this.stable,
    required this.iterations,
    required this.messages,
  });

  /// 端子 id → 到达该端子的电源电位标签集合（导电路径）。
  final Map<String, Set<String>> potentials;

  /// 已吸合的接触器分组 id 集合（下一轮求解的初始状态）。
  final Set<String> energizedGroups;

  final Map<String, bool> lampOn;
  final Map<String, MotorState> motorState;

  /// 插座是否正确得电（L 孔火线、N 孔零线）。
  final Map<String, bool> socketLive;

  /// 线圈元件 id → 是否得电（KM/KT）。
  final Map<String, bool> coilEnergized;

  final bool shortCircuit;
  final String shortDescription;

  /// 本轮因短路新跳闸的断路器 id / 新熔断的熔断器 id（UI 回写状态）。
  final Set<String> newlyTripped;
  final Set<String> newlyBlown;

  /// 触点振荡（抖动）检测。
  final bool oscillating;
  final bool stable;
  final int iterations;

  /// 状态说明（灯亮/电机转/跳闸原因等），供 UI 状态栏展示。
  final List<String> messages;

  bool isLive(String terminalId) {
    final p = potentials[terminalId] ?? const <String>{};
    return p.any(SimEngine.liveLabels.contains);
  }

  bool hasPotential(String terminalId, String label) =>
      (potentials[terminalId] ?? const <String>{}).contains(label);
}

abstract final class SimEngine {
  static const liveLabels = {'L', 'L1', 'L2', 'L3'};
  static const maxIterations = 24;

  /// 求解入口。[previousEnergized] 为上一轮吸合的接触器组（自锁记忆）。
  static SimResult solve(
    List<SimComponent> components,
    List<SimWire> wires, {
    required bool powerOn,
    Set<String> previousEnergized = const {},
  }) {
    final byId = {for (final c in components) c.id: c};
    final tripped = <String>{
      for (final c in components)
        if (c.tripped) c.id,
    };
    final blown = <String>{
      for (final c in components)
        if (c.blown) c.id,
    };
    final newlyTripped = <String>{};
    final newlyBlown = <String>{};

    var energized = powerOn
        ? previousEnergized
            .where((g) => components.any((c) => c.groupId == g))
            .toSet()
        : <String>{};

    var potentials = <String, Set<String>>{};
    var shortCircuit = false;
    var shortDescription = '';
    var oscillating = false;
    var stable = false;
    var iterations = 0;
    final seenStates = <String>{};

    if (!powerOn) {
      stable = true;
    } else {
      for (var i = 0; i < maxIterations; i++) {
        iterations = i + 1;
        final graph =
            _conductiveGraph(components, wires, energized, tripped, blown);
        potentials = _propagatePotentials(components, graph);

        // ---- 短路检测 ----
        final shortRoots = _shortRoots(components, graph, potentials);
        if (shortRoots.isNotEmpty) {
          shortCircuit = true;
          shortDescription = _describeShort(shortRoots.values.first);
          // 域内闭合的保护器件动作后重新求解。
          var acted = false;
          for (final c in components) {
            final inShort = c.terminals
                .any((t) => shortRoots.containsKey(_rootOf(graph, t.id)));
            if (!inShort) continue;
            if (c.type == SimComponentType.breaker &&
                c.on &&
                !tripped.contains(c.id)) {
              tripped.add(c.id);
              newlyTripped.add(c.id);
              acted = true;
            } else if (c.type == SimComponentType.fuse &&
                !blown.contains(c.id)) {
              blown.add(c.id);
              newlyBlown.add(c.id);
              acted = true;
            }
          }
          if (acted) {
            // 保护动作后接触器失电释放，再求解确认断电状态。
            energized = <String>{};
            continue;
          }
          // 无保护器件可动作：短路持续，全回路断电。
          energized = <String>{};
          stable = true;
          break;
        }
        // 保护已动作过的短路保留报告（跳闸原因），仅无动作时清除。
        if (newlyTripped.isEmpty && newlyBlown.isEmpty) {
          shortCircuit = false;
          shortDescription = '';
        }

        // ---- 线圈得电 → 触点动作 → 迭代 ----
        final next = _energizedCoilGroups(components, potentials);
        if (_sameSet(next, energized)) {
          stable = true;
          break;
        }
        final signature = (next.toList()..sort()).join(',');
        if (seenStates.contains(signature)) {
          oscillating = true;
          energized = <String>{};
          // 以释放状态重算电位，避免把抖动态当稳定结果展示。
          final graph2 =
              _conductiveGraph(components, wires, energized, tripped, blown);
          potentials = _propagatePotentials(components, graph2);
          break;
        }
        seenStates.add(signature);
        energized = next;
      }
      if (!stable && !oscillating && iterations >= maxIterations) {
        oscillating = true;
        energized = <String>{};
      }
    }

    // 无保护短路时负载一律不得电（电源被短路拉垮/上级保护动作）。
    final loadsDead = !powerOn ||
        (shortCircuit &&
            newlyTripped.isEmpty &&
            newlyBlown.isEmpty &&
            _shortPersists(components, wires, energized, tripped, blown));

    final lampOn = <String, bool>{};
    final motorState = <String, MotorState>{};
    final socketLive = <String, bool>{};
    final coilEnergized = <String, bool>{};
    final messages = <String>[];

    for (final c in components) {
      switch (c.type) {
        case SimComponentType.lamp:
          final on = !loadsDead &&
              _loadEnergized(
                  potentials, c.terminal('a').id, c.terminal('b').id);
          lampOn[c.id] = on;
          if (on) messages.add('${c.label} 点亮');
        case SimComponentType.motor:
          final state = loadsDead ? MotorState.off : _motorState(c, potentials);
          motorState[c.id] = state;
          if (state == MotorState.forward || state == MotorState.reverse) {
            messages.add('${c.label} ${state.label}');
          } else if (state == MotorState.singlePhase) {
            messages.add('${c.label} 缺相：三相未全部到达电机，不转');
          }
        case SimComponentType.socket:
          final live = !loadsDead &&
              (potentials[c.terminal('L').id] ?? const <String>{})
                  .any(liveLabels.contains) &&
              (potentials[c.terminal('N').id] ?? const <String>{})
                  .contains('N');
          socketLive[c.id] = live;
          if (live) messages.add('${c.label} 已得电（左零右火正确）');
        case SimComponentType.contactorCoil:
        case SimComponentType.timerCoil:
          final on = !loadsDead &&
              _loadEnergized(
                  potentials, c.terminal('A1').id, c.terminal('A2').id);
          coilEnergized[c.id] = on;
          if (on) messages.add('${c.label} 得电吸合');
        default:
          break;
      }
    }

    if (!powerOn) {
      messages.insert(0, '未通电：合上“通电”开关后开始求解');
    } else if (shortCircuit) {
      final acted = [
        for (final id in newlyTripped) '${byId[id]?.label} 跳闸',
        for (final id in newlyBlown) '${byId[id]?.label} 熔断',
      ];
      messages.insert(
          0,
          acted.isEmpty
              ? '短路！$shortDescription，回路无保护器件动作，已断电'
              : '短路！$shortDescription，${acted.join('、')}，回路已断电');
    } else if (oscillating) {
      messages.insert(0, '触点振荡：线圈回路串入自身常闭触点等会造成抖动，已释放');
    } else if (messages.isEmpty) {
      messages.add('已通电，但无负载得电（回路未接通或开关未合）');
    }

    return SimResult(
      potentials: potentials,
      energizedGroups: energized,
      lampOn: lampOn,
      motorState: motorState,
      socketLive: socketLive,
      coilEnergized: coilEnergized,
      shortCircuit: shortCircuit,
      shortDescription: shortDescription,
      newlyTripped: newlyTripped,
      newlyBlown: newlyBlown,
      oscillating: oscillating,
      stable: stable,
      iterations: iterations,
      messages: messages,
    );
  }

  // ---------------------------------------------------------------- 内部

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  static bool _shortPersists(
    List<SimComponent> components,
    List<SimWire> wires,
    Set<String> energized,
    Set<String> tripped,
    Set<String> blown,
  ) {
    final graph =
        _conductiveGraph(components, wires, energized, tripped, blown);
    final potentials = _propagatePotentials(components, graph);
    return _shortRoots(components, graph, potentials).isNotEmpty;
  }

  /// 元件内部导通边（端子 id 对），由当前状态/吸合组决定。
  static List<(String, String)> _internalEdges(
    SimComponent c,
    Set<String> energized,
    Set<String> tripped,
    Set<String> blown,
    bool groupTripped,
    bool groupTimerElapsed,
  ) {
    String id(String key) => c.terminal(key).id;
    final groupOn = c.groupId != null && energized.contains(c.groupId);
    switch (c.type) {
      case SimComponentType.powerSingle:
      case SimComponentType.powerThree:
      case SimComponentType.lamp:
      case SimComponentType.motor:
      case SimComponentType.socket:
      case SimComponentType.contactorCoil:
      case SimComponentType.timerCoil:
        return const []; // 电源/负载不是导电边
      case SimComponentType.breaker:
        if (!c.on || tripped.contains(c.id)) return const [];
        return [
          for (var i = 1; i <= c.variant; i++) (id('in$i'), id('out$i')),
        ];
      case SimComponentType.fuse:
        return blown.contains(c.id) ? const [] : [(id('in'), id('out'))];
      case SimComponentType.switchSingle:
        return c.on ? [(id('in'), id('out'))] : const [];
      case SimComponentType.switchDouble:
        return [(id('com'), id(c.position == 0 ? 'a' : 'b'))];
      case SimComponentType.buttonNO:
        return c.on ? [(id('in'), id('out'))] : const [];
      case SimComponentType.buttonNC:
        return c.on ? const [] : [(id('in'), id('out'))];
      case SimComponentType.contactorMain:
        if (!groupOn) return const [];
        return [
          (id('in1'), id('out1')),
          (id('in2'), id('out2')),
          (id('in3'), id('out3')),
        ];
      case SimComponentType.contactorAuxNO:
        return groupOn ? [(id('in'), id('out'))] : const [];
      case SimComponentType.contactorAuxNC:
        return groupOn ? const [] : [(id('in'), id('out'))];
      case SimComponentType.thermalMain:
        if (groupTripped) return const [];
        return [
          (id('in1'), id('out1')),
          (id('in2'), id('out2')),
          (id('in3'), id('out3')),
        ];
      case SimComponentType.thermalNC:
        return groupTripped ? const [] : [(id('in'), id('out'))];
      case SimComponentType.timerNO:
        return groupTimerElapsed ? [(id('in'), id('out'))] : const [];
      case SimComponentType.timerNC:
        return groupTimerElapsed ? const [] : [(id('in'), id('out'))];
    }
  }

  /// 并查集导电图：返回端子 id → 父节点（路径压缩后用 _rootOf）。
  static Map<String, String> _conductiveGraph(
    List<SimComponent> components,
    List<SimWire> wires,
    Set<String> energized,
    Set<String> tripped,
    Set<String> blown,
  ) {
    final parent = <String, String>{};
    String find(String a) {
      parent.putIfAbsent(a, () => a);
      var root = a;
      while (parent[root] != root) {
        root = parent[root]!;
      }
      var cur = a;
      while (parent[cur] != root) {
        final next = parent[cur]!;
        parent[cur] = root;
        cur = next;
      }
      return root;
    }

    void union(String a, String b) {
      final ra = find(a);
      final rb = find(b);
      if (ra != rb) parent[rb] = ra;
    }

    for (final c in components) {
      for (final t in c.terminals) {
        find(t.id);
      }
    }
    // 热继/时间继电器组状态：组内任一部件跳闸/到时即全组动作。
    final trippedGroups = <String>{
      for (final c in components)
        if (c.tripped && c.groupId != null) c.groupId!,
    };
    final elapsedGroups = <String>{
      for (final c in components)
        if (c.timerElapsed && c.groupId != null) c.groupId!,
    };

    for (final w in wires) {
      if (parent.containsKey(w.a) && parent.containsKey(w.b)) {
        union(w.a, w.b);
      }
    }
    for (final c in components) {
      final edges = _internalEdges(
        c,
        energized,
        tripped,
        blown,
        c.groupId != null && trippedGroups.contains(c.groupId),
        c.groupId != null && elapsedGroups.contains(c.groupId),
      );
      for (final (a, b) in edges) {
        union(a, b);
      }
    }
    // 压缩全部路径，方便 _rootOf 直接查。
    for (final key in parent.keys.toList()) {
      parent[key] = find(key);
    }
    return parent;
  }

  static String _rootOf(Map<String, String> graph, String terminalId) =>
      graph[terminalId] ?? terminalId;

  /// 电位传播：电源端子标签注入其连通域。
  static Map<String, Set<String>> _propagatePotentials(
    List<SimComponent> components,
    Map<String, String> graph,
  ) {
    final rootLabels = <String, Set<String>>{};
    for (final c in components) {
      if (!c.isPower) continue;
      for (final t in c.terminals) {
        // 电源端子 key 即电位标签（L/N/PE/L1/L2/L3）。
        rootLabels.putIfAbsent(_rootOf(graph, t.id), () => {}).add(t.key);
      }
    }
    final potentials = <String, Set<String>>{};
    for (final c in components) {
      for (final t in c.terminals) {
        potentials[t.id] = rootLabels[_rootOf(graph, t.id)] ?? <String>{};
      }
    }
    return potentials;
  }

  /// 短路连通域：root → 冲突电位集合。
  /// 判定：域内含 ≥2 个不同火线标签，或火线与 N，或火线与 PE。
  /// （N 与 PE 同域不判短路——TN 系统中性点接地。）
  static Map<String, Set<String>> _shortRoots(
    List<SimComponent> components,
    Map<String, String> graph,
    Map<String, Set<String>> potentials,
  ) {
    final result = <String, Set<String>>{};
    final seenRoots = <String>{};
    for (final c in components) {
      for (final t in c.terminals) {
        final root = _rootOf(graph, t.id);
        if (!seenRoots.add(root)) continue;
        final labels = potentials[t.id] ?? const <String>{};
        final lives = labels.where(liveLabels.contains).toSet();
        final isShort = lives.length >= 2 ||
            (lives.isNotEmpty && labels.contains('N')) ||
            (lives.isNotEmpty && labels.contains('PE'));
        if (isShort) result[root] = labels;
      }
    }
    return result;
  }

  static String _describeShort(Set<String> labels) {
    final lives = labels.where(liveLabels.contains).toList()..sort();
    if (lives.length >= 2) return '${lives.join('/')} 相间直接连通';
    if (labels.contains('PE')) return '${lives.first} 与 PE 直接连通（接地短路）';
    return '${lives.first} 与 N 直接连通（无负载）';
  }

  /// 两端负载得电：一端火线、另一端 N 或不同火线。
  static bool _loadEnergized(
    Map<String, Set<String>> potentials,
    String a,
    String b,
  ) {
    final pa = potentials[a] ?? const <String>{};
    final pb = potentials[b] ?? const <String>{};
    bool side(Set<String> p, Set<String> q) =>
        p.any(liveLabels.contains) &&
        (q.contains('N') ||
            q.any((l) => liveLabels.contains(l) && !p.contains(l)));
    return side(pa, pb) || side(pb, pa);
  }

  static Set<String> _energizedCoilGroups(
    List<SimComponent> components,
    Map<String, Set<String>> potentials,
  ) {
    final result = <String>{};
    for (final c in components) {
      if (c.type != SimComponentType.contactorCoil) continue;
      if (c.groupId == null) continue;
      if (_loadEnergized(
          potentials, c.terminal('A1').id, c.terminal('A2').id)) {
        result.add(c.groupId!);
      }
    }
    return result;
  }

  static MotorState _motorState(
    SimComponent motor,
    Map<String, Set<String>> potentials,
  ) {
    String? phaseOf(String key) {
      final p = potentials[motor.terminal(key).id] ?? const <String>{};
      for (final l in const ['L1', 'L2', 'L3', 'L']) {
        if (p.contains(l)) return l == 'L' ? 'L1' : l;
      }
      return null;
    }

    final phases = [phaseOf('U'), phaseOf('V'), phaseOf('W')];
    final present = phases.whereType<String>().toSet();
    if (present.isEmpty) return MotorState.off;
    if (present.length < 3) return MotorState.singlePhase;
    final seq = phases.cast<String>().join();
    const forward = {'L1L2L3', 'L2L3L1', 'L3L1L2'};
    return forward.contains(seq) ? MotorState.forward : MotorState.reverse;
  }
}
