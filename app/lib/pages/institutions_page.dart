import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_page.dart';

/// 机构列表（城市筛选）/ 详情 / 班型 / 留资表单。
class InstitutionsPage extends StatefulWidget {
  const InstitutionsPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<InstitutionsPage> createState() => _InstitutionsPageState();
}

class _InstitutionsPageState extends State<InstitutionsPage> {
  late Future<List<Institution>> _future;
  List<String> _cities = const [];
  String _city = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Institution>> _load() async {
    final list = await appState.api.institutions();
    final cities = list.map((e) => e.city).where((c) => c.isNotEmpty).toSet().toList()
      ..sort();
    if (mounted) setState(() => _cities = cities);
    return list;
  }

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        if (_cities.isNotEmpty)
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('全部城市'),
                    selected: _city.isEmpty,
                    onSelected: (_) => setState(() => _city = ''),
                  ),
                ),
                for (final city in _cities)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(city),
                      selected: _city == city,
                      onSelected: (_) => setState(() => _city = city),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: AsyncView<List<Institution>>(
            future: _future,
            onRetry: _retry,
            isEmpty: (list) => list.isEmpty,
            emptyMessage: '暂无入驻机构，服务器添加后将在这里展示',
            emptyIcon: Icons.business_outlined,
            builder: (all) {
              final list =
                  _city.isEmpty ? all : all.where((e) => e.city == _city).toList();
              if (list.isEmpty) {
                return const EmptyView(message: '该城市暂无机构，换个城市看看');
              }
              return RefreshIndicator(
                onRefresh: () async => _retry(),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final inst = list[i];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => pushPage(
                          context,
                          Routes.institutionDetail,
                          InstitutionDetailPage(
                              institutionId: inst.id, title: inst.name),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CoverImage(
                                url: inst.coverUrl,
                                width: 92,
                                height: 74,
                                icon: Icons.business_outlined,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(inst.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 6),
                                    if (inst.city.isNotEmpty ||
                                        inst.address.isNotEmpty)
                                      Text(
                                        [inst.city, inst.address]
                                            .where((s) => s.isNotEmpty)
                                            .join(' · '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary),
                                      ),
                                    if (inst.intro.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(inst.intro,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12)),
                                    ],
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right,
                                  color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
    return Scaffold(appBar: AppBar(title: const Text('机构报名')), body: body);
  }
}

class InstitutionDetailPage extends StatefulWidget {
  const InstitutionDetailPage({
    super.key,
    required this.institutionId,
    this.title = '机构详情',
  });
  final int institutionId;
  final String title;

  @override
  State<InstitutionDetailPage> createState() => _InstitutionDetailPageState();
}

class _InstitutionDetailPageState extends State<InstitutionDetailPage> {
  late Future<Institution> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.institution(widget.institutionId);
  }

  void _retry() =>
      setState(() => _future = appState.api.institution(widget.institutionId));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: AsyncView<Institution>(
        future: _future,
        onRetry: _retry,
        builder: (inst) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            CoverImage(
              url: inst.coverUrl,
              height: 180,
              icon: Icons.business_outlined,
              borderRadius: 0,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(inst.name,
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  if (inst.city.isNotEmpty)
                    _infoRow(Icons.place_outlined, inst.city),
                  if (inst.address.isNotEmpty)
                    _infoRow(Icons.location_on_outlined, inst.address),
                  if (inst.phone.isNotEmpty)
                    InkWell(
                      onTap: () async {
                        await Clipboard.setData(
                            ClipboardData(text: inst.phone));
                        if (context.mounted) {
                          showSnack(context, '机构电话已复制：${inst.phone}');
                        }
                      },
                      child: _infoRow(
                          Icons.phone_outlined, '${inst.phone}（点按复制）'),
                    ),
                  if (inst.intro.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(inst.intro, style: const TextStyle(height: 1.6)),
                  ],
                ],
              ),
            ),
            const SectionHeader(title: '可选班型'),
            if (inst.classTypes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('暂无班型信息，可直接在下方留资咨询。',
                    style: TextStyle(color: AppColors.textSecondary)),
              )
            else
              for (final ct in inst.classTypes)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: ListTile(
                    title: Text(ct.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      if (ct.durationText.isNotEmpty) ct.durationText,
                      if (ct.intro.isNotEmpty) ct.intro,
                    ].join('\n')),
                    trailing: Text(
                      fenToYuan(ct.priceFen),
                      style: const TextStyle(
                          color: AppColors.amberDark,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            const SectionHeader(title: '报名咨询（留资）'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LeadForm(institution: inst),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.navy),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// 留资表单：需登录，提交 POST /api/leads。
class LeadForm extends StatefulWidget {
  const LeadForm({super.key, required this.institution});
  final Institution institution;

  @override
  State<LeadForm> createState() => _LeadFormState();
}

class _LeadFormState extends State<LeadForm> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  int? _classTypeId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _phoneController.text = appState.user?.phone ?? '';
    _nameController.text = appState.user?.nickname ?? '';
    if (widget.institution.classTypes.isNotEmpty) {
      _classTypeId = widget.institution.classTypes.first.id;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!await ensureLogin(context)) return;
    if (!mounted) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty) {
      showSnack(context, '请填写姓名');
      return;
    }
    if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(phone)) {
      showSnack(context, '请填写正确的 11 位手机号');
      return;
    }
    setState(() => _submitting = true);
    try {
      await appState.api.submitLead(
        institutionId: widget.institution.id,
        classTypeId: _classTypeId,
        name: name,
        phone: phone,
        note: _noteController.text.trim(),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('提交成功'),
          content: const Text('机构老师会尽快与你联系，请保持电话畅通。'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      _noteController.clear();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.institution.classTypes.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: _classTypeId,
                decoration: const InputDecoration(
                  labelText: '意向班型',
                  prefixIcon: Icon(Icons.school_outlined),
                ),
                items: widget.institution.classTypes
                    .map((ct) =>
                        DropdownMenuItem(value: ct.id, child: Text(ct.name)))
                    .toList(),
                onChanged: (v) => setState(() => _classTypeId = v),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '姓名',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              maxLength: 11,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: '手机号',
                prefixIcon: Icon(Icons.phone_android_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '备注（选填）',
                hintText: '如：想了解周末班、考试时间等',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('提交报名咨询'),
            ),
            const SizedBox(height: 8),
            const Text(
              '提交即表示同意机构通过电话与你联系；本期不在线收费。',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
