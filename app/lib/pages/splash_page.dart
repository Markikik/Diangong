import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import 'main_shell.dart';

const provinces = <String>[
  '北京',
  '天津',
  '河北',
  '山西',
  '内蒙古',
  '辽宁',
  '吉林',
  '黑龙江',
  '上海',
  '江苏',
  '浙江',
  '安徽',
  '福建',
  '江西',
  '山东',
  '河南',
  '湖北',
  '湖南',
  '广东',
  '广西',
  '海南',
  '重庆',
  '四川',
  '贵州',
  '云南',
  '西藏',
  '陕西',
  '甘肃',
  '青海',
  '宁夏',
  '新疆',
  '其他',
];

/// 启动页：短暂品牌展示后，已选科目进首页，未选进首次选择页。
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    appState.refreshConfig();
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final Widget next = appState.onboarded
        ? const MainShell()
        : const SelectSubjectPage(firstTime: true);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        settings: RouteSettings(
            name: appState.onboarded ? Routes.shell : Routes.selectSubject),
        builder: (_) => next,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.navy,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: AppColors.amber,
              child: Icon(Icons.bolt, color: AppColors.navy, size: 52),
            ),
            SizedBox(height: 18),
            Text('电工通',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4)),
            SizedBox(height: 8),
            Text('理论 · 章节 · 实操 · 接线',
                style: TextStyle(color: Colors.white70, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/// 工种大类收纳：左侧大类竖排，右侧常考科目 + 分组科目网格。
/// 目前只有特种作业操作证 8 科有题库；其余大类显示「筹备中」且不可进，
/// 不放假科目。科目数据来自接口，本地只做分组与图标映射，新增科目
/// 未映射时自动落入「其他科目」组，不会丢失。
class _SubjectCategory {
  const _SubjectCategory(this.name, {this.hasBank = false});
  final String name;

  /// 是否已有题库可考（无题库大类只展示筹备中）。
  final bool hasBank;
}

const _categories = <_SubjectCategory>[
  _SubjectCategory('特种作业操作证', hasBank: true),
  _SubjectCategory('特种设备作业'),
  _SubjectCategory('建筑类从业'),
  _SubjectCategory('职业技能鉴定'),
  _SubjectCategory('煤矿作业'),
  _SubjectCategory('无人机'),
  _SubjectCategory('主要负责人'),
  _SubjectCategory('安全生产管理人员'),
];

/// 科目分组（按 code）：电工作业五科 + 焊接 + 高处 + 制冷。
const _subjectGroups = <(String, List<String>)>[
  ('电工作业', ['dydg', 'gydg', 'dldl', 'jdbh', 'dqsy']),
  ('焊接与热切割作业', ['hg']),
  ('高处作业', ['gczy']),
  ('制冷作业', ['sazl']),
];

/// 常考科目（按 code 顺序展示）。
const _hotCodes = ['dydg', 'gydg', 'hg', 'gczy', 'sazl'];

/// 科目图标与配色（自绘渐变图标，线条图形 + 品牌色）。
(IconData, List<Color>) _subjectIcon(Subject subject) {
  return switch (subject.code) {
    'dydg' => (Icons.bolt, IconPalette.subjectLow),
    'gydg' => (Icons.flash_on, IconPalette.subjectHigh),
    'hg' => (Icons.precision_manufacturing, IconPalette.subjectWeld),
    'dldl' => (Icons.cable, IconPalette.subjectCable),
    'jdbh' => (Icons.shield_outlined, IconPalette.subjectRelay),
    'dqsy' => (Icons.fact_check_outlined, IconPalette.subjectTest),
    'gczy' => (Icons.height, IconPalette.subjectHeight),
    'sazl' => (Icons.ac_unit, IconPalette.subjectFridge),
    _ => (Icons.electrical_services_outlined, IconPalette.subjectDefault),
  };
}

/// 首次选择 / 切换工种：左侧大类收纳 + 右侧科目网格（带题量），
/// 选科目后记住选择并回理论页；省份为学习偏好（跨省通办，不暗示地域限制）。
class SelectSubjectPage extends StatefulWidget {
  const SelectSubjectPage({super.key, this.firstTime = false});
  final bool firstTime;

  @override
  State<SelectSubjectPage> createState() => _SelectSubjectPageState();
}

class _SelectSubjectPageState extends State<SelectSubjectPage> {
  late Future<List<Subject>> _future;
  int _categoryIndex = 0;
  String _province = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _province = appState.province;
    _future = appState.api.subjects();
  }

  void _retry() => setState(() => _future = appState.api.subjects());

  Future<void> _pick(Subject subject) async {
    if (_saving) return;
    if (widget.firstTime && _province.isEmpty) {
      showSnack(context, '请先在下方选择所在省份，再点科目进入');
      return;
    }
    setState(() => _saving = true);
    await appState.saveSelection(
      subjectId: subject.id,
      subjectName: subject.name,
      province: _province.isEmpty ? appState.province : _province,
    );
    if (!mounted) return;
    if (widget.firstTime) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: Routes.shell),
          builder: (_) => const MainShell(),
        ),
      );
    } else {
      showSnack(context, '已切换到${subject.name}');
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstTime ? '选择工种' : '切换工种'),
        automaticallyImplyLeading: !widget.firstTime,
        actions: [
          IconButton(
            tooltip: '服务器设置',
            icon: const Icon(Icons.dns_outlined),
            onPressed: () async {
              final saved = await showServerSettingsDialog(context);
              if (saved && mounted) _retry();
            },
          ),
        ],
      ),
      body: AsyncView<List<Subject>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: '服务器暂无科目数据，请确认后端已启动后重试',
        builder: (subjects) {
          final category = _categories[_categoryIndex];
          return Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _categoryRail(),
                    Expanded(
                      child: category.hasBank
                          ? _subjectPane(subjects)
                          : _comingSoonPane(category),
                    ),
                  ],
                ),
              ),
              _provinceBar(subjects),
            ],
          );
        },
      ),
    );
  }

  Widget _categoryRail() {
    return Container(
      width: 104,
      color: Colors.white,
      child: ListView.builder(
        itemCount: _categories.length,
        itemBuilder: (context, i) {
          final category = _categories[i];
          final selected = i == _categoryIndex;
          return InkWell(
            onTap: () => setState(() => _categoryIndex = i),
            child: Container(
              color: selected ? AppColors.bg : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              child: Column(
                children: [
                  Text(
                    category.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      color:
                          selected ? AppColors.navy : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 26,
                    height: 3,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.amber : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  if (!category.hasBank) ...[
                    const SizedBox(height: 4),
                    const Text('筹备中',
                        style: TextStyle(
                            fontSize: 10, color: AppColors.textSecondary)),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _comingSoonPane(_SubjectCategory category) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIcon(
                icon: Icons.construction_outlined,
                colors: IconPalette.custom,
                size: 64),
            const SizedBox(height: 16),
            Text('${category.name}题库筹备中',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
              '该大类题库正在筹备，暂未开放。先从左侧「特种作业操作证」选择科目刷题。',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _subjectPane(List<Subject> subjects) {
    final byCode = {for (final s in subjects) s.code: s};
    final hot = [
      for (final code in _hotCodes)
        if (byCode[code] != null) byCode[code]!,
    ];
    final groupedCodes = <String>{};
    final sections = <(String, List<Subject>)>[];
    if (hot.isNotEmpty) sections.add(('常考科目', hot));
    for (final group in _subjectGroups) {
      final list = [
        for (final code in group.$2)
          if (byCode[code] != null) byCode[code]!,
      ];
      groupedCodes.addAll(group.$2);
      if (list.isNotEmpty) sections.add((group.$1, list));
    }
    final others =
        subjects.where((s) => !groupedCodes.contains(s.code)).toList();
    if (others.isNotEmpty) sections.add(('其他科目', others));

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.amber.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 18, color: AppColors.amberDark),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '防爆电气作业已并入低压电工（旧证换发低压电工证），不设独立科目，备考防爆电气请选择「低压电工」。',
                  style: TextStyle(fontSize: 12, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        for (final section in sections) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 20, 2, 12),
            child: Row(
              children: [
                const _Diamond(),
                const SizedBox(width: 8),
                Text(section.$1,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy)),
                const SizedBox(width: 8),
                const _Diamond(),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 138,
            ),
            itemCount: section.$2.length,
            itemBuilder: (context, i) => _subjectCard(section.$2[i]),
          ),
        ],
      ],
    );
  }

  Widget _subjectCard(Subject subject) {
    final selected = appState.subjectId == subject.id;
    final (icon, colors) = _subjectIcon(subject);
    return Card(
      margin: EdgeInsets.zero,
      color: selected ? AppColors.amber.withValues(alpha: 0.14) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.amberDark : Colors.transparent,
          width: 1.6,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _saving ? null : () => _pick(subject),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon: icon, colors: colors, size: 52),
              const SizedBox(height: 10),
              Text(
                subject.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                subject.questionCount > 0
                    ? '题库 ${subject.questionCount} 题'
                    : '题库筹备中',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary),
              ),
              if (selected) ...[
                const SizedBox(height: 4),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle,
                        size: 14, color: AppColors.amberDark),
                    SizedBox(width: 4),
                    Text('当前工种',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.amberDark,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _provinceBar(List<Subject> subjects) {
    return SafeArea(
      top: false,
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.place_outlined,
                    size: 18, color: AppColors.navy),
                const SizedBox(width: 6),
                const Text('备考城市（省份）',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _province.isEmpty ? null : _province,
                    isDense: true,
                    decoration: const InputDecoration(
                      labelText: '省份',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: provinces
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) async {
                      setState(() => _province = v ?? '');
                      if (!widget.firstTime && _province.isNotEmpty) {
                        await appState.saveSelection(
                          subjectId: appState.subjectId,
                          subjectName: appState.subjectName,
                          province: _province,
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              '省份仅用于学习偏好。特种作业证跨省通办，已取消户籍和从业地限制，异地可报考、换证。点科目卡即切换并返回。',
              style: TextStyle(
                  fontSize: 11, color: AppColors.textSecondary, height: 1.45),
            ),
            if (widget.firstTime) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () async {
                  await appState.saveSelection(
                    subjectId: subjects.isNotEmpty ? subjects.first.id : null,
                    subjectName: subjects.isNotEmpty ? subjects.first.name : '',
                    province: _province.isEmpty ? '其他' : _province,
                  );
                  if (!context.mounted) return;
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      settings: const RouteSettings(name: Routes.shell),
                      builder: (_) => const MainShell(),
                    ),
                  );
                },
                child: const Text('先逛逛，稍后再选'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Diamond extends StatelessWidget {
  const _Diamond();
  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.7853981633974483,
      child: Container(
        width: 7,
        height: 7,
        color: AppColors.amber.withValues(alpha: 0.75),
      ),
    );
  }
}
