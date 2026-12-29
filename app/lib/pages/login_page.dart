import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'static_pages.dart';

/// 需登录时调用：已登录直接返回 true；未登录跳登录页，登录成功返回 true。
Future<bool> ensureLogin(BuildContext context) async {
  if (appState.isLoggedIn) return true;
  final result = await pushPage<bool>(context, Routes.login, const LoginPage());
  return result == true && appState.isLoggedIn;
}

/// 手机号 + 验证码登录（测试期固定测试码 123456，页面明示标注）。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  bool _agreed = false;
  bool _sending = false;
  bool _loggingIn = false;
  int _countdown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  bool get _phoneValid =>
      RegExp(r'^1[3-9]\d{9}$').hasMatch(_phoneController.text.trim());

  Future<void> _sendCode() async {
    if (!_phoneValid) {
      showSnack(context, '请输入正确的 11 位手机号');
      return;
    }
    setState(() => _sending = true);
    try {
      await appState.api.sendCode(_phoneController.text.trim());
      if (!mounted) return;
      showSnack(context, '验证码已发送（测试期固定测试码 123456）');
      setState(() => _countdown = 60);
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _countdown--;
          if (_countdown <= 0) timer.cancel();
        });
      });
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _login() async {
    if (!_phoneValid) {
      showSnack(context, '请输入正确的 11 位手机号');
      return;
    }
    if (_codeController.text.trim().isEmpty) {
      showSnack(context, '请输入验证码（测试码 123456）');
      return;
    }
    if (!_agreed) {
      showSnack(context, '请先阅读并同意用户协议与隐私政策');
      return;
    }
    setState(() => _loggingIn = true);
    try {
      final result = await appState.api.login(
        _phoneController.text.trim(),
        _codeController.text.trim(),
      );
      await appState.setLogin(result.token, result.user);
      if (!mounted) return;
      showSnack(context, '登录成功');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _loggingIn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('登录')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            const Center(
              child: CircleAvatar(
                radius: 36,
                backgroundColor: AppColors.navy,
                child: Icon(Icons.bolt, color: AppColors.amber, size: 40),
              ),
            ),
            const SizedBox(height: 14),
            const Center(
              child: Text('电工通',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text('登录后同步答题记录、错题与成绩',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              maxLength: 11,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: '手机号',
                hintText: '请输入 11 位手机号',
                prefixIcon: Icon(Icons.phone_android_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: '验证码',
                      hintText: '测试码 123456',
                      prefixIcon: Icon(Icons.sms_outlined),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: (_sending || _countdown > 0) ? null : _sendCode,
                  child: Text(_countdown > 0 ? '${_countdown}s 后重发' : '获取验证码'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppColors.amberDark),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '测试期说明：验证码为固定测试码 123456，正式上线后切换短信验证码。',
                      style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _loggingIn ? null : _login,
              child: _loggingIn
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('登录'),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: _agreed,
                  onChanged: (v) => setState(() => _agreed = v ?? false),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Wrap(
                      children: [
                        const Text('我已阅读并同意', style: TextStyle(fontSize: 12)),
                        GestureDetector(
                          onTap: () => pushPage(
                              context, Routes.agreement, const AgreementPage()),
                          child: const Text('《用户协议》',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.navyLight)),
                        ),
                        const Text('与', style: TextStyle(fontSize: 12)),
                        GestureDetector(
                          onTap: () => pushPage(
                              context, Routes.privacy, const PrivacyPage()),
                          child: const Text('《隐私政策》',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.navyLight)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
