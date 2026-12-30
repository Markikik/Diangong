import 'dart:convert';

/// 数据模型，字段对齐 docs/API契约.md。解析做容错：
/// 数字可能为 num/String，options/answer 可能是 JSON 字符串、数组或对象。
int asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String)
    return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  return fallback;
}

double asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

String asStr(dynamic v, [String fallback = '']) =>
    v == null ? fallback : v.toString();

bool asBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return false;
}

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, value) => MapEntry(k.toString(), value));
  if (v is String && v.isNotEmpty) {
    try {
      final decoded = jsonDecode(v);
      if (decoded is Map) return asMap(decoded);
    } catch (_) {}
  }
  return <String, dynamic>{};
}

List<dynamic> asList(dynamic v) {
  if (v is List) return v;
  if (v is String && v.isNotEmpty) {
    try {
      final decoded = jsonDecode(v);
      if (decoded is List) return decoded;
    } catch (_) {}
  }
  return const [];
}

/// 分页信封 data: {list,total,page,pageSize}；也兼容 data 直接是数组。
List<T> parsePageList<T>(
    dynamic data, T Function(Map<String, dynamic>) fromJson) {
  final raw = data is Map ? asList(data['list']) : asList(data);
  return raw.map((e) => fromJson(asMap(e))).toList();
}

String fenToYuan(int fen) {
  if (fen <= 0) return '价格咨询';
  final yuan = fen / 100;
  return '¥${yuan == yuan.roundToDouble() ? yuan.toInt() : yuan.toStringAsFixed(2)}';
}

String formatDateTime(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  final l = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

String formatDuration(int sec) {
  if (sec <= 0) return '';
  final m = sec ~/ 60;
  final s = sec % 60;
  if (m >= 60) return '${m ~/ 60}小时${m % 60}分';
  return s == 0 ? '$m分钟' : '$m分$s秒';
}

class AppUser {
  const AppUser({
    required this.id,
    required this.phone,
    this.nickname = '',
    this.avatarUrl = '',
    this.province = '',
    this.subject = '',
  });
  final int id;
  final String phone;
  final String nickname;
  final String avatarUrl;
  final String province;
  final String subject;

  String get displayName => nickname.isNotEmpty ? nickname : phone;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: asInt(j['id']),
        phone: asStr(j['phone']),
        nickname: asStr(j['nickname']),
        avatarUrl: asStr(j['avatar_url']),
        province: asStr(j['province']),
        subject: asStr(j['subject']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'nickname': nickname,
        'avatar_url': avatarUrl,
        'province': province,
        'subject': subject,
      };
}

class Subject {
  const Subject({
    required this.id,
    required this.name,
    this.code = '',
    this.questionCount = 0,
  });
  final int id;
  final String name;
  final String code;
  final int questionCount;
  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: asInt(j['id']),
        name: asStr(j['name']),
        code: asStr(j['code']),
        questionCount: asInt(
            j['question_count'] ?? j['count'] ?? j['total'] ?? j['questions']),
      );
}

/// 章节刷题进度（stats.chapters 与章节接口合并后使用）。
class ChapterProgress {
  const ChapterProgress({
    required this.id,
    required this.name,
    this.questionCount = 0,
    this.answeredCount = 0,
  });
  final int id;
  final String name;
  final int questionCount;
  final int answeredCount;

  double get ratio =>
      questionCount <= 0 ? 0 : (answeredCount / questionCount).clamp(0, 1);
  bool get finished => questionCount > 0 && answeredCount >= questionCount;

  factory ChapterProgress.fromJson(Map<String, dynamic> j) => ChapterProgress(
        id: asInt(j['id'] ?? j['chapter_id']),
        name: asStr(j['name']),
        questionCount: asInt(j['question_count'] ?? j['count'] ?? j['total']),
        answeredCount: asInt(j['answered_count'] ?? j['answered']),
      );
}

/// 合并章节列表与 stats 章节进度：以章节接口顺序为准，stats 补已刷数；
/// 章节接口为空时直接用 stats 章节。
List<ChapterProgress> mergeChapterProgress(
  List<Chapter> chapters,
  List<ChapterProgress> progress,
) {
  if (chapters.isEmpty) return progress;
  final byId = {for (final c in progress) c.id: c};
  return [
    for (final c in chapters)
      ChapterProgress(
        id: c.id,
        name: c.name,
        questionCount: c.questionCount > 0
            ? c.questionCount
            : (byId[c.id]?.questionCount ?? 0),
        answeredCount: byId[c.id]?.answeredCount ?? 0,
      ),
  ];
}

/// 个人学习数据（GET /api/me/stats）。
class UserStats {
  const UserStats({
    this.subjectId = 0,
    this.totalQuestions = 0,
    this.answeredQuestions = 0,
    this.answerCount = 0,
    this.correctCount = 0,
    this.accuracy,
    this.wrongCount = 0,
    this.favoriteCount = 0,
    this.examCount = 0,
    this.bestScore,
    this.latestScore,
    this.chapters = const [],
  });
  final int subjectId;
  final int totalQuestions;
  final int answeredQuestions; // 已刷题数（去重）
  final int answerCount; // 累计答题次数
  final int correctCount;
  final double? accuracy; // 0-100，无数据为 null
  final int wrongCount;
  final int favoriteCount;
  final int examCount;
  final double? bestScore;
  final double? latestScore;
  final List<ChapterProgress> chapters;

  double get progressRatio => totalQuestions <= 0
      ? 0
      : (answeredQuestions / totalQuestions).clamp(0, 1);

  factory UserStats.fromJson(Map<String, dynamic> j) => UserStats(
        subjectId: asInt(j['subject_id']),
        totalQuestions: asInt(j['total_questions']),
        answeredQuestions: asInt(j['answered_questions']),
        answerCount: asInt(j['answer_count']),
        correctCount: asInt(j['correct_count']),
        accuracy: j['accuracy'] == null ? null : asDouble(j['accuracy']),
        wrongCount: asInt(j['wrong_count']),
        favoriteCount: asInt(j['favorite_count']),
        examCount: asInt(j['exam_count']),
        bestScore: j['best_score'] == null ? null : asDouble(j['best_score']),
        latestScore:
            j['latest_score'] == null ? null : asDouble(j['latest_score']),
        chapters: asList(j['chapters'])
            .map((e) => ChapterProgress.fromJson(asMap(e)))
            .toList(),
      );
}

class Chapter {
  const Chapter({
    required this.id,
    required this.subjectId,
    required this.name,
    this.sort = 0,
    this.questionCount = 0,
  });
  final int id;
  final int subjectId;
  final String name;
  final int sort;
  final int questionCount;
  factory Chapter.fromJson(Map<String, dynamic> j) => Chapter(
        id: asInt(j['id']),
        subjectId: asInt(j['subject_id']),
        name: asStr(j['name']),
        sort: asInt(j['sort']),
        questionCount: asInt(
            j['question_count'] ?? j['count'] ?? j['total'] ?? j['questions']),
      );
}

/// 选项统一成文本列表；答案统一成字母列表（如 ["A"] / ["A","C"]）。
List<String> parseOptions(dynamic raw) {
  final decoded = raw is String ? _tryDecode(raw) : raw;
  if (decoded is List) {
    return decoded
        .map((e) {
          final text = e is Map
              ? asStr(e['text'] ?? e['content'] ?? e['label'] ?? e['value'])
              : asStr(e);
          // 去掉选项自带的 "A. " 前缀，字母徽标由 UI 统一渲染
          return text.replaceFirst(RegExp(r'^[A-Ha-h][.、．:：]\s*'), '');
        })
        .where((s) => s.isNotEmpty)
        .toList();
  }
  if (decoded is Map) {
    final keys = decoded.keys.map((k) => k.toString()).toList()..sort();
    return keys.map((k) => asStr(decoded[k])).toList();
  }
  return const [];
}

dynamic _tryDecode(String s) {
  try {
    return jsonDecode(s);
  } catch (_) {
    return s;
  }
}

List<String> parseAnswer(dynamic raw, List<String> options) {
  final decoded = raw is String ? _tryDecode(raw) : raw;
  final items = decoded is List ? decoded : [decoded];
  final result = <String>[];
  for (final item in items) {
    if (item == null) continue;
    final s = item.toString().trim();
    if (s.isEmpty) continue;
    // 字母答案 A-D（也兼容 "AC" 连写）
    if (RegExp(r'^[A-Ha-h]+$').hasMatch(s) && s.length <= 8) {
      for (final ch in s.toUpperCase().split('')) {
        if (!result.contains(ch)) result.add(ch);
      }
      continue;
    }
    // 数字下标 0/1/2...
    final idx = int.tryParse(s);
    if (idx != null && idx >= 0 && idx < 8) {
      final letter = String.fromCharCode(65 + idx);
      if (!result.contains(letter)) result.add(letter);
      continue;
    }
    // 答案是选项原文（如判断题 "正确"）
    final pos = options.indexOf(s);
    if (pos >= 0) {
      final letter = String.fromCharCode(65 + pos);
      if (!result.contains(letter)) result.add(letter);
    } else if (s == '正确' || s == '对' || s == 'true') {
      if (!result.contains('A')) result.add('A');
    } else if (s == '错误' || s == '错' || s == 'false') {
      if (!result.contains('B')) result.add('B');
    }
  }
  result.sort();
  return result;
}

class Question {
  const Question({
    required this.id,
    required this.subjectId,
    required this.chapterId,
    required this.type,
    required this.stem,
    required this.options,
    this.answer = const [],
    this.explanation = '',
    this.difficulty = 0,
    this.accessLevel = 'free',
    this.wrongCount = 0,
    this.favorited,
  });
  final int id;
  final int subjectId;
  final int chapterId;
  final String type; // single | multi | judge
  final String stem;
  final List<String> options;
  final List<String> answer; // 字母列表；模考组卷为空
  final String explanation;
  final int difficulty;
  final String accessLevel;
  final int wrongCount;
  final bool? favorited;

  bool get isMulti => type == 'multi';
  String get typeLabel => switch (type) {
        'multi' => '多选题',
        'judge' => '判断题',
        _ => '单选题',
      };
  List<String> get effectiveOptions => options.isNotEmpty
      ? options
      : (type == 'judge' ? const ['正确', '错误'] : const []);

  factory Question.fromJson(Map<String, dynamic> j) {
    final options = parseOptions(j['options'] ?? j['options_json']);
    final effective = options.isNotEmpty
        ? options
        : (asStr(j['type']) == 'judge' ? const ['正确', '错误'] : options);
    return Question(
      id: asInt(j['id'] ?? j['question_id']),
      subjectId: asInt(j['subject_id']),
      chapterId: asInt(j['chapter_id']),
      type: asStr(j['type'], 'single'),
      stem: asStr(j['stem'] ?? j['title'] ?? j['content']),
      options: options,
      answer: parseAnswer(j['answer'] ?? j['answer_json'], effective),
      explanation: asStr(j['explanation'] ?? j['analysis']),
      difficulty: asInt(j['difficulty']),
      accessLevel: asStr(j['access_level'], 'free'),
      wrongCount: asInt(j['wrong_count']),
      favorited: j.containsKey('favorited') ? asBool(j['favorited']) : null,
    );
  }

  Question copyWith({bool? favorited}) => Question(
        id: id,
        subjectId: subjectId,
        chapterId: chapterId,
        type: type,
        stem: stem,
        options: options,
        answer: answer,
        explanation: explanation,
        difficulty: difficulty,
        accessLevel: accessLevel,
        wrongCount: wrongCount,
        favorited: favorited ?? this.favorited,
      );
}

class BannerItem {
  const BannerItem({
    required this.id,
    required this.title,
    this.imageUrl = '',
    this.linkType = '',
    this.linkValue = '',
  });
  final int id;
  final String title;
  final String imageUrl;
  final String linkType;
  final String linkValue;
  factory BannerItem.fromJson(Map<String, dynamic> j) => BannerItem(
        id: asInt(j['id']),
        title: asStr(j['title']),
        imageUrl: asStr(j['image_url']),
        linkType: asStr(j['link_type']),
        linkValue: asStr(j['link_value']),
      );
}

class Shortcut {
  const Shortcut({
    required this.id,
    required this.title,
    this.icon = '',
    this.linkType = '',
    this.linkValue = '',
  });
  final int id;
  final String title;
  final String icon;
  final String linkType;
  final String linkValue;
  factory Shortcut.fromJson(Map<String, dynamic> j) => Shortcut(
        id: asInt(j['id']),
        title: asStr(j['title']),
        icon: asStr(j['icon']),
        linkType: asStr(j['link_type']),
        linkValue: asStr(j['link_value']),
      );
}

class Course {
  const Course({
    required this.id,
    required this.title,
    this.coverUrl = '',
    this.intro = '',
    this.subjectId = 0,
    this.accessLevel = 'free',
    this.lessons = const [],
  });
  final int id;
  final String title;
  final String coverUrl;
  final String intro;
  final int subjectId;
  final String accessLevel;
  final List<Lesson> lessons;
  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: asInt(j['id']),
        title: asStr(j['title']),
        coverUrl: asStr(j['cover_url']),
        intro: asStr(j['intro']),
        subjectId: asInt(j['subject_id']),
        accessLevel: asStr(j['access_level'], 'free'),
        lessons:
            asList(j['lessons']).map((e) => Lesson.fromJson(asMap(e))).toList(),
      );
}

class Lesson {
  const Lesson({
    required this.id,
    required this.courseId,
    required this.title,
    this.videoUrl = '',
    this.durationSec = 0,
    this.accessLevel = 'free',
  });
  final int id;
  final int courseId;
  final String title;
  final String videoUrl;
  final int durationSec;
  final String accessLevel;
  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
        id: asInt(j['id']),
        courseId: asInt(j['course_id']),
        title: asStr(j['title']),
        videoUrl: asStr(j['video_url']),
        durationSec: asInt(j['duration_sec']),
        accessLevel: asStr(j['access_level'], 'free'),
      );
}

class LiveRoom {
  const LiveRoom({
    required this.id,
    required this.title,
    this.teacher = '',
    this.coverUrl = '',
    this.status = 'scheduled',
    this.startAt = '',
    this.playUrl = '',
    this.intro = '',
  });
  final int id;
  final String title;
  final String teacher;
  final String coverUrl;
  final String status; // scheduled | live | ended
  final String startAt;
  final String playUrl;
  final String intro;
  String get statusLabel => switch (status) {
        'live' => '直播中',
        'ended' => '已结束',
        _ => '待开播',
      };
  factory LiveRoom.fromJson(Map<String, dynamic> j) => LiveRoom(
        id: asInt(j['id']),
        title: asStr(j['title']),
        teacher: asStr(j['teacher']),
        coverUrl: asStr(j['cover_url']),
        status: asStr(j['status'], 'scheduled'),
        startAt: asStr(j['start_at']),
        playUrl: asStr(j['play_url']),
        intro: asStr(j['intro']),
      );
}

class Institution {
  const Institution({
    required this.id,
    required this.name,
    this.city = '',
    this.coverUrl = '',
    this.intro = '',
    this.address = '',
    this.phone = '',
    this.classTypes = const [],
  });
  final int id;
  final String name;
  final String city;
  final String coverUrl;
  final String intro;
  final String address;
  final String phone;
  final List<ClassType> classTypes;
  factory Institution.fromJson(Map<String, dynamic> j) => Institution(
        id: asInt(j['id']),
        name: asStr(j['name']),
        city: asStr(j['city']),
        coverUrl: asStr(j['cover_url']),
        intro: asStr(j['intro']),
        address: asStr(j['address']),
        phone: asStr(j['phone']),
        classTypes: asList(j['class_types'])
            .map((e) => ClassType.fromJson(asMap(e)))
            .toList(),
      );
}

class ClassType {
  const ClassType({
    required this.id,
    required this.institutionId,
    required this.name,
    this.priceFen = 0,
    this.intro = '',
    this.durationText = '',
  });
  final int id;
  final int institutionId;
  final String name;
  final int priceFen;
  final String intro;
  final String durationText;
  factory ClassType.fromJson(Map<String, dynamic> j) => ClassType(
        id: asInt(j['id']),
        institutionId: asInt(j['institution_id']),
        name: asStr(j['name']),
        priceFen: asInt(j['price_fen']),
        intro: asStr(j['intro']),
        durationText: asStr(j['duration_text']),
      );
}

class Book {
  const Book({
    required this.id,
    required this.title,
    this.coverUrl = '',
    this.author = '',
    this.priceFen = 0,
    this.intro = '',
    this.stock = 0,
  });
  final int id;
  final String title;
  final String coverUrl;
  final String author;
  final int priceFen;
  final String intro;
  final int stock;
  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: asInt(j['id']),
        title: asStr(j['title']),
        coverUrl: asStr(j['cover_url']),
        author: asStr(j['author']),
        priceFen: asInt(j['price_fen']),
        intro: asStr(j['intro']),
        stock: asInt(j['stock']),
      );
}

class Article {
  const Article({
    required this.id,
    required this.title,
    this.category = '',
    this.contentHtml = '',
  });
  final int id;
  final String title;
  final String category;
  final String contentHtml;
  factory Article.fromJson(Map<String, dynamic> j) => Article(
        id: asInt(j['id']),
        title: asStr(j['title']),
        category: asStr(j['category']),
        contentHtml: asStr(j['content_html'] ?? j['content']),
      );
}

class HomeData {
  const HomeData({
    this.banners = const [],
    this.shortcuts = const [],
    this.courses = const [],
    this.articles = const [],
  });
  final List<BannerItem> banners;
  final List<Shortcut> shortcuts;
  final List<Course> courses;
  final List<Article> articles;
  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
        banners: asList(j['banners'])
            .map((e) => BannerItem.fromJson(asMap(e)))
            .toList(),
        shortcuts: asList(j['shortcuts'])
            .map((e) => Shortcut.fromJson(asMap(e)))
            .toList(),
        courses: asList(j['recommended_courses'] ?? j['courses'])
            .map((e) => Course.fromJson(asMap(e)))
            .toList(),
        articles: asList(j['articles'])
            .map((e) => Article.fromJson(asMap(e)))
            .toList(),
      );
}

class AppConfig {
  const AppConfig({
    this.showVipEntry = false,
    this.showOrderEntry = false,
    this.showActivation = false,
    this.appVersion = '',
  });
  final bool showVipEntry;
  final bool showOrderEntry;
  final bool showActivation;
  final String appVersion;
  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        showVipEntry: asBool(j['show_vip_entry']),
        showOrderEntry: asBool(j['show_order_entry']),
        showActivation: asBool(j['show_activation']),
        appVersion: asStr(j['app_version']),
      );
}

class ExamPaper {
  const ExamPaper({
    required this.paperId,
    required this.questions,
    required this.durationSec,
    required this.passScore,
  });
  final dynamic paperId; // 契约未定类型，提交时原样回传
  final List<Question> questions;
  final int durationSec;
  final int passScore;
  factory ExamPaper.fromJson(Map<String, dynamic> j) => ExamPaper(
        paperId: j['paper_id'] ?? j['id'],
        questions: asList(j['questions'])
            .map((e) => Question.fromJson(asMap(e)))
            .toList(),
        durationSec: asInt(j['duration_sec'], 3600),
        passScore: asInt(j['pass_score'], 60),
      );
}

class ExamResult {
  const ExamResult({
    required this.score,
    required this.total,
    required this.correctCount,
    required this.passed,
    this.detail = const [],
  });
  final double score;
  final int total;
  final int correctCount;
  final bool passed;
  final List<Map<String, dynamic>> detail;
  factory ExamResult.fromJson(Map<String, dynamic> j) => ExamResult(
        score: asDouble(j['score']),
        total: asInt(j['total']),
        correctCount: asInt(j['correct_count']),
        passed: asBool(j['passed']),
        detail: asList(j['detail']).map(asMap).toList(),
      );
}

class ExamRecord {
  const ExamRecord({
    required this.id,
    required this.subjectId,
    required this.score,
    required this.total,
    required this.correctCount,
    required this.durationSec,
    this.createdAt = '',
  });
  final int id;
  final int subjectId;
  final double score;
  final int total;
  final int correctCount;
  final int durationSec;
  final String createdAt;
  factory ExamRecord.fromJson(Map<String, dynamic> j) => ExamRecord(
        id: asInt(j['id']),
        subjectId: asInt(j['subject_id']),
        score: asDouble(j['score']),
        total: asInt(j['total']),
        correctCount: asInt(j['correct_count']),
        durationSec: asInt(j['duration_sec']),
        createdAt: asStr(j['created_at']),
      );
}

class RankingEntry {
  const RankingEntry(
      {required this.nickname, required this.score, this.rank = 0});
  final String nickname;
  final double score;
  final int rank;
  factory RankingEntry.fromJson(Map<String, dynamic> j) => RankingEntry(
        nickname: asStr(j['nickname'] ?? j['name'], '学员'),
        score: asDouble(j['score']),
        rank: asInt(j['rank']),
      );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    this.type = '',
    this.priceFen = 0,
  });
  final int id;
  final String name;
  final String type;
  final int priceFen;
  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: asInt(j['id']),
        name: asStr(j['name'] ?? j['title']),
        type: asStr(j['type']),
        priceFen: asInt(j['price_fen']),
      );
}
