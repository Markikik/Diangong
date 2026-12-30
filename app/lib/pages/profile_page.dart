import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'articles_page.dart';
import 'exam_page.dart';
import 'login_page.dart';
import 'question_list_page.dart';
import 'report_page.dart';
import 'splash_page.dart';
import 'static_pages.dart';
import 'vip_page.dart';

/// 个人中心（我的 Tab）。
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final body = ListenableBuilder(
      listenable: appState.revision,
      builder: (context, _) {
        final user = appState.user;
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.navy, AppColors.navyLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.amber,
                    foregroundColor: AppColors.navy,
                    child: user != null && user.avatarUrl.isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              user.avatarUrl,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.person, size: 32),
                            ),
                          )
                        : const Icon(Icons.person, size: 32),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appState.isLoggedIn ? user!.displayName : '未登录',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          appState.isLoggedIn
                              ? [
                                  user!.phone,
                                  if (appState.subjectName.isNotEmpty)
                                    appState.subjectName,
                                  if (appState.province.isNotEmpty)
                                    appState.province,
                                ].join(' · ')
                              : '登录后同步错题、收藏与成绩',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  if (!appState.isLoggedIn)
                    FilledButton(
                      onPressed: () =>
                          pushPage(context, Routes.login, const LoginPage()),
                      child: const Text('登录/注册'),
                    ),
                ],
              ),
            ),
            const SectionHeader(title: '备考设置'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _tile(
                    context,
                    icon: Icons.place_outlined,
                    title: '备考城市',
                    subtitle:
                        appState.province.isEmpty ? '未设置' : appState.province,
                    onTap: () => _pickProvince(context),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.electrical_services_outlined,
                    title: '切换工种',
                    subtitle: appState.subjectName.isEmpty
                        ? '未选择'
                        : appState.subjectName,
                    onTap: () => pushPage(context, Routes.selectSubject,
                        const SelectSubjectPage()),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.timer_outlined,
                    title: '考试倒计时',
                    onTap: () => pushPage(
                        context, Routes.countdown, const CountdownPage()),
                  ),
                ],
              ),
            ),
            const SectionHeader(title: '我的学习'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _tile(
                    context,
                    icon: Icons.error_outline,
                    title: '我的错题',
                    onTap: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.wrongBook,
                            const QuestionListPage.wrong());
                      }
                    },
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.star_border,
                    title: '我的收藏',
                    onTap: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.favorites,
                            const QuestionListPage.favorites());
                      }
                    },
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.assignment_outlined,
                    title: '我的成绩',
                    onTap: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.examRecords,
                            const ExamRecordsPage());
                      }
                    },
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.bar_chart_outlined,
                    title: '数据报告',
                    onTap: () => pushPage(
                        context, Routes.report, const DataReportPage()),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.restart_alt_outlined,
                    title: '重置做题记录',
                    subtitle: '清除答题、错题与模考记录，保留收藏',
                    onTap: () => _resetRecords(context),
                  ),
                ],
              ),
            ),
            if (appState.config.showVipEntry ||
                appState.config.showOrderEntry) ...[
              const SectionHeader(title: '会员服务（预留）'),
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    if (appState.config.showVipEntry)
                      _tile(
                        context,
                        icon: Icons.workspace_premium_outlined,
                        title: 'VIP 会员',
                        subtitle: '本期全部免费，后期开通',
                        onTap: () =>
                            pushPage(context, Routes.vip, const VipPage()),
                      ),
                    if (appState.config.showVipEntry &&
                        appState.config.showOrderEntry)
                      const Divider(height: 1),
                    if (appState.config.showOrderEntry)
                      _tile(
                        context,
                        icon: Icons.receipt_long_outlined,
                        title: '我的订单',
                        onTap: () async {
                          if (await ensureLogin(context) && context.mounted) {
                            pushPage(
                                context, Routes.orders, const OrdersPage());
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
            const SectionHeader(title: '账号与设置'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _tile(
                    context,
                    icon: Icons.badge_outlined,
                    title: '资料编辑',
                    onTap: () async {
                      if (await ensureLogin(context) && context.mounted) {
                        pushPage(context, Routes.editProfile,
                            const EditProfilePage());
                      }
                    },
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.help_outline,
                    title: '帮助与反馈',
                    subtitle: '常见问题与题目纠错说明',
                    onTap: () => pushPage(context, Routes.faq, const FaqPage()),
                  ),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.settings_outlined,
                    title: '设置',
                    onTap: () => pushPage(
                        context, Routes.settings, const SettingsPage()),
                  ),
                  const Divider(height: 1),
                  _tile(context,
                      icon: Icons.share_outlined,
                      title: '分享电工通',
                      onTap: () => SharePlus.instance.share(
                            ShareParams(
                                text: '【电工通】电工考试免费刷题、模拟考试、实操接线与学习工具，备考好帮手！'),
                          )),
                  const Divider(height: 1),
                  _tile(
                    context,
                    icon: Icons.info_outline,
                    title: '关于电工通',
                    subtitle: 'v0.1.0',
                    onTap: () =>
                        pushPage(context, Routes.about, const AboutPage()),
                  ),
                ],
              ),
            ),
            if (appState.isLoggedIn) ...[
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.logout_outlined),
                  label: const Text('退出登录'),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('退出登录'),
                        content: const Text('退出后本地仍保留科目选择，学习记录保存在账号下。'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            child: const Text('退出'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await appState.logout();
                      if (context.mounted) showSnack(context, '已退出登录');
                    }
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
    return Scaffold(appBar: AppBar(title: const Text('我的')), body: body);
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.navy),
      title: Text(title),
      subtitle: (subtitle == null || subtitle.isEmpty) ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  /// 备考城市（省份）选择弹窗，真实保存到本地选择。
  Future<void> _pickProvince(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text('选择备考城市（省份）',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final province in provinces)
                    ListTile(
                      title: Text(province),
                      trailing: province == appState.province
                          ? const Icon(Icons.check_circle,
                              color: AppColors.amberDark)
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop(province),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    await appState.saveSelection(
      subjectId: appState.subjectId,
      subjectName: appState.subjectName,
      province: picked,
    );
    if (context.mounted) showSnack(context, '备考城市已设为$picked');
  }

  /// 重置做题记录：未登录先登录，二次确认后调后端并清本地断点进度。
  Future<void> _resetRecords(BuildContext context) async {
    if (!await ensureLogin(context) || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('重置做题记录'),
        content: const Text(
            '将清除你的答题记录、错题本与模拟考试记录（收藏保留），本地刷题进度也会一并清除。此操作不可恢复，确认重置吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认重置'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await appState.api.resetRecords();
      await appState.clearAllQuizProgress();
      if (context.mounted) showSnack(context, '做题记录已重置，收藏已保留');
    } catch (e) {
      if (context.mounted) showSnack(context, '重置失败：${errorMessage(e)}');
    }
  }
}

/// 资料编辑：昵称 / 省份 / 科目（PUT /api/me）。
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _nicknameController = TextEditingController();
  String _province = '';
  String _subject = '';
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await appState.api.me();
      await appState.updateUser(user);
      if (!mounted) return;
      setState(() {
        _nicknameController.text = user.nickname;
        _province =
            user.province.isNotEmpty ? user.province : appState.province;
        _subject =
            user.subject.isNotEmpty ? user.subject : appState.subjectName;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      // 拉取失败时用本地缓存填充，仍可编辑保存
      final user = appState.user;
      setState(() {
        _nicknameController.text = user?.nickname ?? '';
        _province = appState.province;
        _subject = appState.subjectName;
        _loading = false;
        _error = errorMessage(e);
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final user = await appState.api.updateMe(
        nickname: _nicknameController.text.trim(),
        province: _province,
        subject: _subject,
      );
      await appState.updateUser(user);
      if (!mounted) return;
      showSnack(context, '资料已保存');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('资料编辑')),
      body: _loading
          ? const LoadingView()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('资料拉取失败（$_error），当前显示本地缓存。',
                          style: const TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _nicknameController,
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: '昵称',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue:
                        provinces.contains(_province) ? _province : null,
                    decoration: const InputDecoration(
                      labelText: '省份',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                    items: provinces
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) => setState(() => _province = v ?? ''),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: ValueKey(_subject),
                    initialValue: _subject,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: '科目（在科目选择页切换）',
                      prefixIcon: Icon(Icons.electrical_services_outlined),
                    ),
                    onTap: () async {
                      await pushPage(context, Routes.selectSubject,
                          const SelectSubjectPage());
                      if (mounted) {
                        setState(() {
                          _subject = appState.subjectName;
                          _province = appState.province;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('保存'),
                  ),
                ],
              ),
            ),
    );
  }
}

/// 设置：服务器地址、清除本地数据、协议与关于。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const SectionHeader(title: '服务'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                ListenableBuilder(
                  listenable: appState.revision,
                  builder: (context, _) => ListTile(
                    leading:
                        const Icon(Icons.dns_outlined, color: AppColors.navy),
                    title: const Text('服务器地址'),
                    subtitle: Text(appState.baseUrl),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => pushPage(context, Routes.serverSettings,
                        const ServerSettingsPage()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.delete_outline, color: AppColors.navy),
                  title: const Text('清除本地数据'),
                  subtitle: const Text('登录、科目选择、倒计时与刷题进度'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('清除本地数据'),
                        content: const Text(
                            '将退出登录并清除科目选择、考试倒计时与本地刷题进度（服务器地址保留）。账号下的学习记录不受影响。'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            child: const Text('清除'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await appState.clearLocalData();
                      if (context.mounted) {
                        showSnack(context, '本地数据已清除');
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(name: Routes.splash),
                            builder: (_) => const SplashPage(),
                          ),
                          (route) => false,
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          const SectionHeader(title: '协议与关于'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined,
                      color: AppColors.navy),
                  title: const Text('用户协议'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => pushPage(
                      context, Routes.agreement, const AgreementPage()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined,
                      color: AppColors.navy),
                  title: const Text('隐私政策'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      pushPage(context, Routes.privacy, const PrivacyPage()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.info_outline, color: AppColors.navy),
                  title: const Text('关于电工通'),
                  subtitle: const Text('版本 0.1.0'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      pushPage(context, Routes.about, const AboutPage()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// API base URL 设置（持久化；默认测试后端地址，可改）。
class ServerSettingsPage extends StatefulWidget {
  const ServerSettingsPage({super.key});

  @override
  State<ServerSettingsPage> createState() => _ServerSettingsPageState();
}

class _ServerSettingsPageState extends State<ServerSettingsPage> {
  late final TextEditingController _controller;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: appState.baseUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _valid(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _save({bool test = false}) async {
    final url = _controller.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (!_valid(url)) {
      showSnack(context, '请输入合法地址，如 http://192.168.1.10:8787');
      return;
    }
    await appState.setBaseUrl(url);
    if (!mounted) return;
    if (!test) {
      showSnack(context, '服务器地址已保存');
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _testing = true);
    try {
      await appState.api.config();
      await appState.refreshConfig();
      if (mounted) showSnack(context, '连接成功，服务器地址已保存');
    } catch (e) {
      if (mounted) {
        showSnack(context, '地址已保存，但连接测试失败：${errorMessage(e)}');
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('服务器地址')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: AppState.defaultBaseUrl,
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '默认地址为测试后端，真机可直接使用；'
              '如需切换服务器，填新地址（如 https://api.example.com）保存即可，'
              '保存后回到上一页会自动重试加载。',
              style: TextStyle(
                  fontSize: 12, color: AppColors.textSecondary, height: 1.6),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _testing ? null : () => _save(),
              child: const Text('保存'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: _testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.network_check_outlined),
              label: const Text('保存并测试连接'),
              onPressed: _testing ? null : () => _save(test: true),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                _controller.text = AppState.defaultBaseUrl;
              },
              child: const Text('恢复默认地址'),
            ),
          ],
        ),
      ),
    );
  }
}
