import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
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
            Text('刷题 · 模考 · 实操 · 学习',
                style: TextStyle(color: Colors.white70, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/// 首次（及后续切换）选科目 / 省份，本地持久化。
class SelectSubjectPage extends StatefulWidget {
  const SelectSubjectPage({super.key, this.firstTime = false});
  final bool firstTime;

  @override
  State<SelectSubjectPage> createState() => _SelectSubjectPageState();
}

class _SelectSubjectPageState extends State<SelectSubjectPage> {
  late Future<List<Subject>> _future;
  Subject? _selected;
  String _province = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _province = appState.province;
    _future = appState.api.subjects();
  }

  void _retry() => setState(() => _future = appState.api.subjects());

  Future<void> _confirm(List<Subject> subjects) async {
    final subject = _selected ??
        subjects.where((s) => s.id == appState.subjectId).firstOrNull ??
        (subjects.isNotEmpty ? subjects.first : null);
    if (subject == null) {
      showSnack(context, '暂无可选科目，请稍后重试');
      return;
    }
    if (_province.isEmpty) {
      showSnack(context, '请选择所在省份');
      return;
    }
    setState(() => _saving = true);
    await appState.saveSelection(
      subjectId: subject.id,
      subjectName: subject.name,
      province: _province,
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
      showSnack(context, '已切换到${subject.name} · $_province');
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.firstTime ? '选择科目' : '切换科目 / 省份'),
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
          final selectedId = _selected?.id ?? appState.subjectId;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('你备考的是哪个科目？',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text('选择后首页与刷题将按该科目推荐，可随时切换。',
                    style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline,
                          size: 18, color: AppColors.amberDark),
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
                const SizedBox(height: 18),
                for (final subject in subjects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      color: selectedId == subject.id
                          ? AppColors.amber.withValues(alpha: 0.15)
                          : Colors.white,
                      child: ListTile(
                        leading: const Icon(Icons.electrical_services_outlined,
                            color: AppColors.navy),
                        title: Text(subject.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: subject.questionCount > 0
                            ? Text('题库 ${subject.questionCount} 题')
                            : null,
                        trailing: selectedId == subject.id
                            ? const Icon(Icons.check_circle,
                                color: AppColors.amberDark)
                            : const Icon(Icons.circle_outlined,
                                color: AppColors.divider),
                        onTap: () => setState(() => _selected = subject),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text('所在省份',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                  '仅用于学习偏好。特种作业证跨省通办，已取消户籍和从业地限制，异地可报考、换证。',
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.5),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _province.isEmpty ? null : _province,
                  decoration: const InputDecoration(
                    labelText: '省份',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                  items: provinces
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (v) => setState(() => _province = v ?? ''),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: _saving ? null : () => _confirm(subjects),
                  child: Text(widget.firstTime ? '开始学习' : '保存'),
                ),
                if (widget.firstTime) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () async {
                      await appState.saveSelection(
                        subjectId:
                            subjects.isNotEmpty ? subjects.first.id : null,
                        subjectName:
                            subjects.isNotEmpty ? subjects.first.name : '',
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
          );
        },
      ),
    );
  }
}
