import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../models/models.dart';

/// 全局状态单例：本地持久化（科目/省份、服务器地址、登录、倒计时）+ 远程开关。
/// UI 通过 [revision] 监听变化重建，无第三方状态管理依赖。
class AppState {
  AppState._();
  static final AppState instance = AppState._();

  /// 测试后端（Atlanta）地址，真机开箱可连；正式运营换域名时改这里。
  static const defaultBaseUrl = 'http://135.126.194.119:8787';

  /// 旧版模拟器默认地址：已保存该地址的真机用户自动迁移到新默认。
  static const legacyEmulatorBaseUrl = 'http://10.0.2.2:8787';

  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ApiClient api = ApiClient(baseUrl: defaultBaseUrl);

  SharedPreferences? _prefs;
  bool onboarded = false;
  int? subjectId;
  String subjectName = '';
  String province = '';
  String? token;
  AppUser? user;
  AppConfig config = const AppConfig();
  DateTime? examDate;
  final Set<int> liveReminders = <int>{};

  bool get isLoggedIn => token != null && token!.isNotEmpty && user != null;
  String get baseUrl => api.baseUrl;

  void _notify() => revision.value++;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    onboarded = p.getBool('onboarded') ?? false;
    subjectId = p.getInt('subject_id');
    subjectName = p.getString('subject_name') ?? '';
    province = p.getString('province') ?? '';
    final savedBaseUrl = p.getString('base_url');
    if (savedBaseUrl == null ||
        savedBaseUrl.trim().isEmpty ||
        savedBaseUrl.contains('10.0.2.2')) {
      // 首次启动或旧模拟器地址：迁移到新默认并落盘，避免真机卡死在超时页。
      api.baseUrl = defaultBaseUrl;
      await p.setString('base_url', defaultBaseUrl);
    } else {
      api.baseUrl = savedBaseUrl;
    }
    token = p.getString('token');
    api.token = token;
    final userJson = p.getString('user');
    if (userJson != null && userJson.isNotEmpty) {
      try {
        user = AppUser.fromJson(asMap(jsonDecode(userJson)));
      } catch (_) {
        user = null;
      }
    }
    final examDateStr = p.getString('exam_date');
    examDate = examDateStr == null ? null : DateTime.tryParse(examDateStr);
    liveReminders.addAll(
      (p.getStringList('live_reminders') ?? const [])
          .map(int.tryParse)
          .whereType<int>(),
    );
  }

  /// 拉取远程开关（付费入口显隐）。失败保持默认隐藏，不阻塞启动。
  Future<void> refreshConfig() async {
    try {
      config = await api.config();
      _notify();
    } catch (_) {
      // 离线/服务器未起时保持默认：付费入口隐藏。
    }
  }

  Future<void> saveSelection({
    required int? subjectId,
    required String subjectName,
    required String province,
  }) async {
    this.subjectId = subjectId;
    this.subjectName = subjectName;
    this.province = province;
    onboarded = true;
    final p = _prefs;
    if (p != null) {
      if (subjectId != null) await p.setInt('subject_id', subjectId);
      await p.setString('subject_name', subjectName);
      await p.setString('province', province);
      await p.setBool('onboarded', true);
    }
    _notify();
  }

  Future<void> setBaseUrl(String url) async {
    api.baseUrl = url.trim();
    await _prefs?.setString('base_url', api.baseUrl);
    _notify();
  }

  Future<void> setLogin(String newToken, AppUser newUser) async {
    token = newToken;
    user = newUser;
    api.token = newToken;
    final p = _prefs;
    if (p != null) {
      await p.setString('token', newToken);
      await p.setString('user', jsonEncode(newUser.toJson()));
    }
    _notify();
  }

  Future<void> updateUser(AppUser newUser) async {
    user = newUser;
    await _prefs?.setString('user', jsonEncode(newUser.toJson()));
    _notify();
  }

  Future<void> logout() async {
    token = null;
    user = null;
    api.token = null;
    final p = _prefs;
    if (p != null) {
      await p.remove('token');
      await p.remove('user');
    }
    _notify();
  }

  Future<void> setExamDate(DateTime? date) async {
    examDate = date;
    final p = _prefs;
    if (p != null) {
      if (date == null) {
        await p.remove('exam_date');
      } else {
        await p.setString('exam_date', date.toIso8601String());
      }
    }
    _notify();
  }

  Future<void> toggleLiveReminder(int roomId) async {
    if (!liveReminders.remove(roomId)) liveReminders.add(roomId);
    await _prefs?.setStringList(
      'live_reminders',
      liveReminders.map((e) => '$e').toList(),
    );
    _notify();
  }

  // ---- 刷题断点进度（本地保存，key 形如 seq_<科目> / chapter_<科目>_<章节>）----
  int quizProgress(String key) => _prefs?.getInt('quiz_progress_$key') ?? 0;

  Future<void> setQuizProgress(String key, int index) async {
    if (index <= 0) {
      await _prefs?.remove('quiz_progress_$key');
    } else {
      await _prefs?.setInt('quiz_progress_$key', index);
    }
  }

  Future<void> clearQuizProgress(String key) => setQuizProgress(key, 0);

  /// 重置做题记录/清本地数据时一并清掉全部断点进度。
  Future<void> clearAllQuizProgress() async {
    final p = _prefs;
    if (p == null) return;
    for (final key
        in p.getKeys().where((k) => k.startsWith('quiz_progress_'))) {
      await p.remove(key);
    }
  }

  /// 清除本地数据（登录、选择、倒计时、提醒），保留服务器地址。
  Future<void> clearLocalData() async {
    final keepBaseUrl = api.baseUrl;
    await _prefs?.clear();
    await _prefs?.setString('base_url', keepBaseUrl);
    onboarded = false;
    subjectId = null;
    subjectName = '';
    province = '';
    token = null;
    user = null;
    api.token = null;
    examDate = null;
    liveReminders.clear();
    _notify();
  }
}

final appState = AppState.instance;
