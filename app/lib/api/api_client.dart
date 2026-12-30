import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  bool get isUnauthorized => statusCode == 401;
  @override
  String toString() => message;
}

/// 契约接口客户端：信封 {code,message,data}，Bearer 鉴权。
class ApiClient {
  ApiClient({required this.baseUrl, this.token});

  String baseUrl;
  String? token;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$base$path').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token!.isNotEmpty)
          'Authorization': 'Bearer $token',
      };

  Future<dynamic> _send(Future<http.Response> future) async {
    final http.Response res;
    try {
      res = await future.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('请求超时，请检查网络与服务器地址');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('无法连接服务器，请检查网络与服务器地址（设置中可修改）');
    }
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('服务器响应异常（HTTP ${res.statusCode}）',
          statusCode: res.statusCode);
    }
    if (body is Map) {
      final code = asInt(body['code'], res.statusCode == 200 ? 0 : -1);
      final message = asStr(body['message'], '请求失败');
      if (res.statusCode == 401 || code == 401) {
        throw ApiException(message.isEmpty ? '登录已过期，请重新登录' : message,
            statusCode: 401);
      }
      if (code != 0) {
        throw ApiException(message, statusCode: res.statusCode);
      }
      return body['data'];
    }
    if (res.statusCode >= 400) {
      throw ApiException('请求失败（HTTP ${res.statusCode}）',
          statusCode: res.statusCode);
    }
    return body;
  }

  Future<dynamic> get(String path, [Map<String, String>? query]) =>
      _send(http.get(_uri(path, query), headers: _headers));

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send(
        http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})),
      );

  Future<dynamic> put(String path, Map<String, dynamic> body) => _send(
        http.put(_uri(path), headers: _headers, body: jsonEncode(body)),
      );

  // ---- 账号 ----
  Future<void> sendCode(String phone) async {
    await post('/api/auth/send-code', {'phone': phone});
  }

  Future<({String token, AppUser user})> login(
      String phone, String code) async {
    final data =
        asMap(await post('/api/auth/login', {'phone': phone, 'code': code}));
    return (
      token: asStr(data['token']),
      user: AppUser.fromJson(asMap(data['user'])),
    );
  }

  Future<AppUser> me() async => AppUser.fromJson(asMap(await get('/api/me')));

  Future<AppUser> updateMe({
    required String nickname,
    required String province,
    required String subject,
  }) async =>
      AppUser.fromJson(asMap(await put('/api/me', {
        'nickname': nickname,
        'province': province,
        'subject': subject,
      })));

  // ---- 首页 / 运营 ----
  Future<HomeData> home() async =>
      HomeData.fromJson(asMap(await get('/api/home')));

  Future<AppConfig> config() async =>
      AppConfig.fromJson(asMap(await get('/api/config')));

  Future<List<Article>> articles({String? category}) async => parsePageList(
        await get('/api/articles', {
          'page': '1',
          'pageSize': '50',
          if (category != null && category.isNotEmpty) 'category': category,
        }),
        Article.fromJson,
      );

  Future<Article> article(int id) async =>
      Article.fromJson(asMap(await get('/api/articles/$id')));

  // ---- 刷题 ----
  Future<List<Subject>> subjects() async =>
      parsePageList(await get('/api/subjects'), Subject.fromJson);

  Future<List<Chapter>> chapters(int subjectId) async => parsePageList(
        await get('/api/subjects/$subjectId/chapters'),
        Chapter.fromJson,
      );

  Future<List<Question>> questions({
    required int subjectId,
    int? chapterId,
    String mode = 'sequential',
    String? type,
    int? difficulty,
    int page = 1,
    int pageSize = 50,
  }) async =>
      parsePageList(
        await get('/api/questions', {
          'subject_id': '$subjectId',
          'mode': mode,
          'page': '$page',
          'pageSize': '$pageSize',
          if (chapterId != null) 'chapter_id': '$chapterId',
          if (type != null && type.isNotEmpty) 'type': type,
          if (difficulty != null) 'difficulty': '$difficulty',
        }),
        Question.fromJson,
      );

  /// 错题本；[minWrong] 不为空时只取错过至少该次数的高频错题。
  Future<List<Question>> wrongQuestions({int? minWrong}) async => parsePageList(
        await get('/api/questions/wrong', {
          'page': '1',
          'pageSize': '100',
          if (minWrong != null) 'min_wrong': '$minWrong',
        }),
        Question.fromJson,
      );

  /// 个人学习数据（需登录）：进度、正确率、错题/收藏/模考概况与章节进度。
  Future<UserStats> stats(int subjectId) async => UserStats.fromJson(
        asMap(await get('/api/me/stats', {'subject_id': '$subjectId'})),
      );

  /// 重置做题记录（需登录）：清答题/错题/模考记录，保留收藏。
  Future<void> resetRecords() async {
    await post('/api/me/reset-records');
  }

  /// 题目纠错（需登录）：提交后由后台审核处理。
  Future<void> submitCorrection({
    required int questionId,
    required String content,
  }) async {
    await post('/api/corrections', {
      'question_id': questionId,
      'content': content,
    });
  }

  Future<List<Question>> favoriteQuestions() async => parsePageList(
        await get('/api/questions/favorites', {'page': '1', 'pageSize': '100'}),
        Question.fromJson,
      );

  /// 返回服务端判分结果（登录后调用，自动进错题本）。
  Future<({bool correct, List<String> answer, String explanation})>
      submitAnswer({
    required Question question,
    required List<String> chosen,
    required String mode,
  }) async {
    final data = asMap(await post('/api/answers', {
      'question_id': question.id,
      'chosen': chosen,
      'mode': mode,
    }));
    return (
      correct: asBool(data['correct']),
      answer: parseAnswer(data['answer'], question.effectiveOptions),
      explanation: asStr(data['explanation']),
    );
  }

  Future<bool> toggleFavorite(int questionId) async {
    final data = asMap(await post('/api/favorites/$questionId'));
    return asBool(data['favorited']);
  }

  // ---- 模拟考试 ----
  Future<ExamPaper> examPaper(int subjectId) async =>
      ExamPaper.fromJson(asMap(await post('/api/exams/paper', {
        'subject_id': subjectId,
      })));

  Future<ExamResult> submitExam({
    required dynamic paperId,
    required Map<int, List<String>> answers,
    required int durationSec,
  }) async =>
      ExamResult.fromJson(asMap(await post('/api/exams/submit', {
        'paper_id': paperId,
        'answers': answers.map((k, v) => MapEntry('$k', v)),
        'duration_sec': durationSec,
      })));

  Future<List<ExamRecord>> examRecords() async => parsePageList(
        await get('/api/exams/records', {'page': '1', 'pageSize': '50'}),
        ExamRecord.fromJson,
      );

  Future<List<RankingEntry>> ranking(int subjectId) async => parsePageList(
        await get('/api/exams/ranking', {'subject_id': '$subjectId'}),
        RankingEntry.fromJson,
      );

  // ---- 课程 / 直播 ----
  Future<List<Course>> courses({int? subjectId}) async => parsePageList(
        await get('/api/courses', {
          'page': '1',
          'pageSize': '50',
          if (subjectId != null) 'subject_id': '$subjectId',
        }),
        Course.fromJson,
      );

  Future<Course> course(int id) async =>
      Course.fromJson(asMap(await get('/api/courses/$id')));

  Future<List<LiveRoom>> liveRooms() async =>
      parsePageList(await get('/api/live-rooms'), LiveRoom.fromJson);

  Future<LiveRoom> liveRoom(int id) async =>
      LiveRoom.fromJson(asMap(await get('/api/live-rooms/$id')));

  // ---- 机构 / 图书 ----
  Future<List<Institution>> institutions({String? city}) async => parsePageList(
        await get('/api/institutions', {
          'page': '1',
          'pageSize': '50',
          if (city != null && city.isNotEmpty) 'city': city,
        }),
        Institution.fromJson,
      );

  Future<Institution> institution(int id) async =>
      Institution.fromJson(asMap(await get('/api/institutions/$id')));

  Future<void> submitLead({
    required int institutionId,
    int? classTypeId,
    required String name,
    required String phone,
    String note = '',
  }) async {
    await post('/api/leads', {
      'institution_id': institutionId,
      if (classTypeId != null) 'class_type_id': classTypeId,
      'name': name,
      'phone': phone,
      'note': note,
    });
  }

  Future<List<Book>> books() async => parsePageList(
        await get('/api/books', {'page': '1', 'pageSize': '50'}),
        Book.fromJson,
      );

  Future<Book> book(int id) async =>
      Book.fromJson(asMap(await get('/api/books/$id')));

  // ---- 付费预留（一期恒免费 / 空列表）----
  /// 权益检查预留：一期服务端恒返回 allowed=true（free_period），
  /// 后期开通付费时客户端不改版即可判权。
  Future<bool> entitlementAllowed(String resourceType, int resourceId) async {
    final data = asMap(await get('/api/entitlement/check', {
      'resource_type': resourceType,
      'resource_id': '$resourceId',
    }));
    return asBool(data['allowed']);
  }

  Future<List<Product>> products() async =>
      parsePageList(await get('/api/products'), Product.fromJson);

  Future<List<Map<String, dynamic>>> orders() async {
    final data = await get('/api/orders');
    final raw = data is Map ? asList(data['list']) : asList(data);
    return raw.map(asMap).toList();
  }
}
