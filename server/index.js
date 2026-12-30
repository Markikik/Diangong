'use strict';
/**
 * 电工通 后端（零依赖）
 * Node 24 内置 http + node:sqlite，`node server/index.js` 直接启动。
 * 接口契约见 ../docs/API契约.md —— 本文件只实现契约，不改契约。
 *
 * 测试期标注：
 *  - 验证码固定测试码 123456（send-code 只写服务端日志，不发短信）
 *  - ADMIN_TOKEN 默认 admin123（env 可改，启动日志警告）
 *  - 视频 URL 为公开测试流（test-streams.mux.dev），非正式课程源
 *  - 付费仅预留：entitlement/check 恒放行，products/orders 一期为空
 */
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');

const PORT = Number(process.env.PORT || 8787);
const ADMIN_TOKEN = process.env.ADMIN_TOKEN || 'admin123';
const TOKEN_SECRET = process.env.TOKEN_SECRET || 'diangong-dev-secret-change-me';
const DB_PATH = process.env.DB_PATH || path.join(__dirname, 'diangong.db');
const ADMIN_DIR = path.join(__dirname, '..', 'admin');
const SEED_QUESTIONS_PATH = path.join(__dirname, '..', 'data', 'seed-questions.json');
const TEST_VIDEO_URL = 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8'; // 公开测试流（标注：测试源）

// ---------------------------------------------------------------- DB
const db = new DatabaseSync(DB_PATH);
db.exec('PRAGMA journal_mode = WAL; PRAGMA foreign_keys = ON;');
db.exec(`
CREATE TABLE IF NOT EXISTS user (
  id INTEGER PRIMARY KEY AUTOINCREMENT, phone TEXT UNIQUE NOT NULL,
  nickname TEXT DEFAULT '', avatar_url TEXT DEFAULT '', province TEXT DEFAULT '',
  subject TEXT DEFAULT '', created_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS subject (
  id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, code TEXT DEFAULT '');
CREATE TABLE IF NOT EXISTS chapter (
  id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER NOT NULL, name TEXT NOT NULL, sort INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS question (
  id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER NOT NULL, chapter_id INTEGER,
  type TEXT NOT NULL DEFAULT 'single', stem TEXT NOT NULL,
  options_json TEXT NOT NULL DEFAULT '[]', answer_json TEXT NOT NULL DEFAULT '[]',
  explanation TEXT DEFAULT '', difficulty INTEGER DEFAULT 1,
  access_level TEXT DEFAULT 'free', status INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS answer_record (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, question_id INTEGER NOT NULL,
  chosen_json TEXT DEFAULT '[]', correct INTEGER DEFAULT 0, mode TEXT DEFAULT '', created_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS wrong_book (
  user_id INTEGER NOT NULL, question_id INTEGER NOT NULL,
  wrong_count INTEGER DEFAULT 1, last_wrong_at TEXT NOT NULL,
  PRIMARY KEY (user_id, question_id));
CREATE TABLE IF NOT EXISTS favorite (
  user_id INTEGER NOT NULL, question_id INTEGER NOT NULL, created_at TEXT NOT NULL,
  PRIMARY KEY (user_id, question_id));
CREATE TABLE IF NOT EXISTS exam_record (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, subject_id INTEGER,
  score INTEGER DEFAULT 0, total INTEGER DEFAULT 100, correct_count INTEGER DEFAULT 0,
  duration_sec INTEGER DEFAULT 0, detail_json TEXT DEFAULT '[]', created_at TEXT NOT NULL);
-- 内部表（契约外）：保存已组卷的题目集合，submit 时按 paper_id 判分、防篡改
CREATE TABLE IF NOT EXISTS exam_paper (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, subject_id INTEGER,
  question_ids_json TEXT NOT NULL DEFAULT '[]', submitted INTEGER DEFAULT 0, created_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS course (
  id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, cover_url TEXT DEFAULT '',
  intro TEXT DEFAULT '', subject_id INTEGER, access_level TEXT DEFAULT 'free',
  status INTEGER DEFAULT 1, sort INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS lesson (
  id INTEGER PRIMARY KEY AUTOINCREMENT, course_id INTEGER NOT NULL, title TEXT NOT NULL,
  video_url TEXT DEFAULT '', duration_sec INTEGER DEFAULT 0, sort INTEGER DEFAULT 0,
  access_level TEXT DEFAULT 'free');
CREATE TABLE IF NOT EXISTS live_room (
  id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, teacher TEXT DEFAULT '',
  cover_url TEXT DEFAULT '', status TEXT DEFAULT 'scheduled', start_at TEXT DEFAULT '',
  play_url TEXT DEFAULT '', intro TEXT DEFAULT '');
CREATE TABLE IF NOT EXISTS institution (
  id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, city TEXT DEFAULT '',
  cover_url TEXT DEFAULT '', intro TEXT DEFAULT '', address TEXT DEFAULT '',
  phone TEXT DEFAULT '', status INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS class_type (
  id INTEGER PRIMARY KEY AUTOINCREMENT, institution_id INTEGER NOT NULL, name TEXT NOT NULL,
  price_fen INTEGER DEFAULT 0, intro TEXT DEFAULT '', duration_text TEXT DEFAULT '');
CREATE TABLE IF NOT EXISTS lead (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, institution_id INTEGER,
  class_type_id INTEGER, name TEXT DEFAULT '', phone TEXT DEFAULT '', note TEXT DEFAULT '',
  created_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS book (
  id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, cover_url TEXT DEFAULT '',
  author TEXT DEFAULT '', price_fen INTEGER DEFAULT 0, intro TEXT DEFAULT '',
  stock INTEGER DEFAULT 0, status INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS banner (
  id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT DEFAULT '', image_url TEXT DEFAULT '',
  link_type TEXT DEFAULT '', link_value TEXT DEFAULT '', sort INTEGER DEFAULT 0, status INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS shortcut (
  id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT DEFAULT '', icon TEXT DEFAULT '',
  link_type TEXT DEFAULT '', link_value TEXT DEFAULT '', sort INTEGER DEFAULT 0, status INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS article (
  id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, category TEXT DEFAULT '',
  content_html TEXT DEFAULT '', sort INTEGER DEFAULT 0, status INTEGER DEFAULT 1);
CREATE TABLE IF NOT EXISTS product (
  id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, type TEXT DEFAULT 'vip',
  price_fen INTEGER DEFAULT 0, ref_id INTEGER, status INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS entitlement (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, type TEXT DEFAULT '',
  starts_at TEXT DEFAULT '', expires_at TEXT DEFAULT '');
CREATE TABLE IF NOT EXISTS orders (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, product_id INTEGER,
  amount_fen INTEGER DEFAULT 0, channel TEXT DEFAULT '', status TEXT DEFAULT '',
  created_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS config (key TEXT PRIMARY KEY, value TEXT DEFAULT '');
CREATE TABLE IF NOT EXISTS correction (
  id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, question_id INTEGER NOT NULL,
  content TEXT NOT NULL, status TEXT DEFAULT 'pending', created_at TEXT NOT NULL);
`);

// ---------------------------------------------------------------- helpers
const now = () => new Date().toISOString();
const all = (sql, ...p) => db.prepare(sql).all(...p);
const get = (sql, ...p) => db.prepare(sql).get(...p);
const run = (sql, ...p) => db.prepare(sql).run(...p);
const count = (table, where = '', ...p) => get(`SELECT COUNT(*) AS c FROM ${table} ${where}`, ...p).c;

function send(res, status, code, message, data) {
  const body = JSON.stringify({ code, message, data: data === undefined ? null : data });
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Admin-Token',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  });
  res.end(body);
}
const ok = (res, data) => send(res, 200, 0, 'ok', data);
const fail = (res, status, message) => send(res, status, status, message, null);

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (c) => {
      size += c.length;
      if (size > 10 * 1024 * 1024) { reject(new Error('请求体过大')); req.destroy(); return; }
      chunks.push(c);
    });
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}
async function readJson(req) {
  const text = await readBody(req);
  if (!text.trim()) return {};
  try { return JSON.parse(text); } catch { throw Object.assign(new Error('请求体不是合法 JSON'), { status: 400 }); }
}

function pageParams(url) {
  const page = Math.max(1, parseInt(url.searchParams.get('page') || '1', 10) || 1);
  const pageSize = Math.min(200, Math.max(1, parseInt(url.searchParams.get('pageSize') || '20', 10) || 20));
  return { page, pageSize, offset: (page - 1) * pageSize };
}
function paged(res, url, total, list) {
  const { page, pageSize } = pageParams(url);
  ok(res, { list, total, page, pageSize });
}

// ---- token（无状态 HMAC 签名，重启不失效；密钥 env TOKEN_SECRET 可改）
function signToken(userId) {
  const payload = Buffer.from(JSON.stringify({ uid: userId, iat: Date.now() })).toString('base64url');
  const sig = crypto.createHmac('sha256', TOKEN_SECRET).update(payload).digest('base64url');
  return `${payload}.${sig}`;
}
function verifyToken(token) {
  if (!token || !token.includes('.')) return null;
  const [payload, sig] = token.split('.');
  const expect = crypto.createHmac('sha256', TOKEN_SECRET).update(payload).digest('base64url');
  if (sig.length !== expect.length || !crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(expect))) return null;
  try {
    const { uid } = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
    return get('SELECT * FROM user WHERE id = ?', uid) || null;
  } catch { return null; }
}
function currentUser(req) {
  const h = req.headers.authorization || '';
  return h.startsWith('Bearer ') ? verifyToken(h.slice(7)) : null;
}
const publicUser = (u) => u && ({
  id: u.id, phone: u.phone, nickname: u.nickname, avatar_url: u.avatar_url,
  province: u.province, subject: u.subject, created_at: u.created_at,
});

// ---- 答案归一化：统一为选项下标数组（与 data/ 导入约定一致：0=A/正确，1=B/错误…）
// chosen/answer 兼容多种写法：2 / [0,2] / "0,2" / "A" / ["A","C"] / "AC" / true / "正确"
function toIndex(v, type) {
  if (typeof v === 'number' && Number.isInteger(v) && v >= 0) return v;
  if (typeof v === 'boolean') return v ? 0 : 1;
  const s = String(v).trim();
  if (/^\d+$/.test(s)) return Number(s);
  if (['正确', '对', '是', 'true', 'T', 't', '√'].includes(s)) return 0;
  if (['错误', '错', '否', 'false', 'F', 'f', '×', 'X', 'x'].includes(s)) return 1;
  if (/^[A-Ha-h]$/.test(s)) return s.toUpperCase().charCodeAt(0) - 65;
  return null;
}
function normalizeChosen(chosen, type) {
  let arr;
  if (Array.isArray(chosen)) arr = chosen;
  else if (chosen === null || chosen === undefined || chosen === '') arr = [];
  else if (typeof chosen === 'string' && /^[A-Ha-h]{2,}$/.test(chosen.trim())) arr = chosen.trim().split('');
  else if (typeof chosen === 'string' && /^[\d,，\s]+$/.test(chosen.trim())) arr = chosen.split(/[,，\s]+/).filter(Boolean);
  else arr = [chosen];
  return [...new Set(arr.map((v) => toIndex(v, type)).filter((v) => v !== null))].sort((a, b) => a - b);
}
function isCorrect(chosen, answer, type) {
  const a = normalizeChosen(chosen, type);
  const b = normalizeChosen(answer, type);
  return a.length > 0 && a.length === b.length && a.every((v, i) => v === b[i]);
}

function mapQuestion(row, { withAnswer = true, userId = null } = {}) {
  const q = {
    id: row.id, subject_id: row.subject_id, chapter_id: row.chapter_id,
    type: row.type, stem: row.stem,
    options: safeParse(row.options_json, []),
    difficulty: row.difficulty, access_level: row.access_level, status: row.status,
  };
  if (withAnswer) { // 一期练习模式带 answer+explanation 本地判分（契约标注）
    q.answer = safeParse(row.answer_json, []);
    q.explanation = row.explanation;
  }
  if (userId) q.favorited = !!get('SELECT 1 AS x FROM favorite WHERE user_id=? AND question_id=?', userId, row.id);
  if (row.wrong_count !== undefined) { q.wrong_count = row.wrong_count; q.last_wrong_at = row.last_wrong_at; }
  return q;
}
function safeParse(text, fallback) {
  try { const v = JSON.parse(text); return v === null ? fallback : v; } catch { return fallback; }
}
function getConfig() {
  const rows = all('SELECT key, value FROM config');
  const map = Object.fromEntries(rows.map((r) => [r.key, r.value]));
  const bool = (k) => map[k] === 'true' || map[k] === '1';
  return {
    show_vip_entry: bool('show_vip_entry'),
    show_order_entry: bool('show_order_entry'),
    show_activation: bool('show_activation'),
    app_version: map.app_version || '0.1.0',
  };
}

// ---------------------------------------------------------------- seed
// 科目码与 data/ 约定一致（八科）：电工五科 + 熔化焊接与热切割 + 高处作业 + 涉氨制冷
// 防爆电气不设独立科目（已并入低压电工）；hg 原「焊工」改名为「熔化焊接与热切割」，code 不变
const SUBJECT_SEED = [
  { name: '低压电工', code: 'dydg', chapters: ['电工基础', '安全用电', '电气线路', '电机与控制', '照明与动力', '仪表测量', '接地与防雷', '消防与急救'] },
  { name: '高压电工', code: 'gydg', chapters: ['高压基础与设备', '高压安全操作', '继电保护与互感器', '变压器运行'] },
  { name: '电力电缆', code: 'dldl', chapters: ['电缆基础与结构', '电缆敷设与安装', '电缆附件与接头', '电缆运行维护与故障'] },
  { name: '继电保护', code: 'jdbh', chapters: ['保护原理与配置', '线路保护', '元件保护', '二次回路与自动装置'] },
  { name: '电气试验', code: 'dqsy', chapters: ['试验基础与仪表', '绝缘试验', '耐压与介质试验', '设备试验与安全'] },
  { name: '熔化焊接与热切割', code: 'hg', chapters: ['焊接基础', '焊接安全', '焊接工艺'] },
  { name: '高处作业', code: 'gczy', chapters: ['高处作业基础与防护', '脚手架与梯子', '防坠落用品', '高处作业安全与应急'] },
  { name: '涉氨制冷', code: 'sazl', chapters: ['制冷基础与氨的性质', '制冷系统与设备', '涉氨安全与防护', '事故应急与处置'] },
];
// 内置 6 道自写示例题（data/seed-questions.json 未到位时的兜底；自创题面，非第三方题库）
const BUILTIN_QUESTIONS = [
  { subject: '低压电工', chapter: '安全用电', type: 'single', difficulty: 1,
    stem: '在干燥环境中，一般认为对人体相对安全的电压不高于多少伏？',
    options: ['36V', '110V', '220V', '380V'], answer: [0],
    explanation: '干燥环境下 36V 及以下通常视为安全电压；潮湿环境要求更低。' },
  { subject: '低压电工', chapter: '安全用电', type: 'judge', difficulty: 1,
    stem: '停电检修时，应先验电确认无电，再装设接地线。',
    options: ['正确', '错误'], answer: [0],
    explanation: '验电是确认设备无电的关键步骤，确认后再接地，防止带电接地。' },
  { subject: '高压电工', chapter: '高压安全操作', type: 'single', difficulty: 2,
    stem: '高压设备验电时，验电器应满足什么要求？',
    options: ['任意电压等级均可', '与被验设备电压等级相适应', '只看外观完好即可', '用低压验电笔代替'],
    answer: [1], explanation: '验电器必须与被验设备的电压等级相适应，并在有电设备上试验确认完好。' },
  { subject: '高压电工', chapter: '高压安全操作', type: 'multi', difficulty: 2,
    stem: '下列哪些属于保证电气作业安全的技术措施？（多选）',
    options: ['停电', '验电', '装设接地线', '悬挂标示牌和装设遮栏'], answer: [0, 1, 2, 3],
    explanation: '停电、验电、接地、悬挂标示牌/遮栏是常见的保证安全技术措施。' },
  { subject: '熔化焊接与热切割', chapter: '焊接安全', type: 'single', difficulty: 1,
    stem: '电弧焊时佩戴防护面罩，主要是为了防护什么？',
    options: ['弧光辐射与飞溅', '噪声', '粉尘气味', '地面湿滑'], answer: [0],
    explanation: '防护面罩主要遮挡电弧强光、紫外线辐射和熔渣飞溅，保护眼睛与面部。' },
  { subject: '熔化焊接与热切割', chapter: '焊接安全', type: 'judge', difficulty: 1,
    stem: '在潮湿环境中进行电焊作业，可以不穿绝缘鞋。',
    options: ['正确', '错误'], answer: [1],
    explanation: '潮湿环境导电性增强，更应穿绝缘鞋并采取防触电措施。' },
];

function ensureSubject(nameOrCode) {
  if (!nameOrCode) return null;
  const key = String(nameOrCode).trim();
  const alias = {
    low: '低压电工', low_voltage: '低压电工', dydg: '低压电工', '低压': '低压电工',
    high: '高压电工', high_voltage: '高压电工', gydg: '高压电工', '高压': '高压电工',
    dldl: '电力电缆', '电缆': '电力电缆',
    jdbh: '继电保护',
    dqsy: '电气试验',
    welder: '熔化焊接与热切割', welding: '熔化焊接与热切割', hg: '熔化焊接与热切割',
    '焊工': '熔化焊接与热切割', '焊接': '熔化焊接与热切割',
    gczy: '高处作业', '高处': '高处作业',
    sazl: '涉氨制冷', '制冷': '涉氨制冷',
  };
  const name = alias[key] || key;
  const seed = SUBJECT_SEED.find((s) => s.name === name || s.code === key);
  // 先按 code 找（科目改名时 code 不变，如 hg 焊工→熔化焊接与热切割，避免重复建科）
  let row = seed
    ? get('SELECT * FROM subject WHERE code = ? OR name = ?', seed.code, name)
    : get('SELECT * FROM subject WHERE name = ? OR code = ?', name, key);
  if (!row) {
    const info = run('INSERT INTO subject (name, code) VALUES (?, ?)', seed ? seed.name : name, seed ? seed.code : key);
    row = get('SELECT * FROM subject WHERE id = ?', Number(info.lastInsertRowid));
  } else if (seed && row.name !== seed.name) {
    run('UPDATE subject SET name = ? WHERE id = ?', seed.name, row.id);
    row = get('SELECT * FROM subject WHERE id = ?', row.id);
  }
  return row;
}
function ensureChapter(subjectId, name) {
  if (!name) {
    return get('SELECT * FROM chapter WHERE subject_id = ? ORDER BY sort, id LIMIT 1', subjectId)
      || ensureChapter(subjectId, '综合练习');
  }
  let row = get('SELECT * FROM chapter WHERE subject_id = ? AND name = ?', subjectId, String(name).trim());
  if (!row) {
    const sort = count('chapter', 'WHERE subject_id = ?', subjectId);
    const info = run('INSERT INTO chapter (subject_id, name, sort) VALUES (?, ?, ?)', subjectId, String(name).trim(), sort);
    row = get('SELECT * FROM chapter WHERE id = ?', Number(info.lastInsertRowid));
  }
  return row;
}

function normalizeType(t) {
  const s = String(t || 'single').trim().toLowerCase();
  if (['multi', 'multiple', '多选', '多选题'].includes(s)) return 'multi';
  if (['judge', 'boolean', '判断', '判断题'].includes(s)) return 'judge';
  return 'single';
}
function normalizeOptions(options, type) {
  let arr = [];
  if (Array.isArray(options)) arr = options;
  else if (options && typeof options === 'object') arr = Object.keys(options).sort().map((k) => options[k]);
  else if (typeof options === 'string' && options.trim()) {
    const t = options.trim();
    if (t.startsWith('[')) arr = safeParse(t, []);
    else arr = t.split(/[|；;\n]/);
  }
  arr = arr.map((o) => String(o).trim().replace(/^[A-Ha-h][.、:：)]\s*/, '')).filter(Boolean);
  if (type === 'judge' && arr.length === 0) arr = ['正确', '错误'];
  return arr;
}
function normalizeAnswer(answer, type) {
  // 下标数组（data 约定）/ "0,2" / "AC" / ["A","C"] / "正确" 统一归一化为下标数组
  if (Array.isArray(answer) || typeof answer === 'boolean' || typeof answer === 'number') {
    return normalizeChosen(answer, type);
  }
  const s = String(answer ?? '').trim();
  if (!s) return [];
  if (s.startsWith('[')) return normalizeChosen(safeParse(s, []), type);
  return normalizeChosen(s, type);
}
function normalizeDifficulty(d) {
  if (typeof d === 'number') return Math.min(3, Math.max(1, d));
  const s = String(d || '').trim();
  if (['简单', '易', 'easy'].includes(s)) return 1;
  if (['困难', '难', 'hard'].includes(s)) return 3;
  const n = parseInt(s, 10);
  return Number.isFinite(n) ? Math.min(3, Math.max(1, n)) : 1;
}

/**
 * 把一条外部题（seed JSON / CSV 行）归一化后插入。返回 'inserted'|'skipped'|'failed'
 * seed 补齐按 stem 去重（dedupe=true）；后台 CSV 导入按 data/导入说明不去重（dedupe=false）。
 */
function insertQuestionDedup(raw, dedupe = true) {
  const stem = String(raw.stem || raw.question || raw.title || raw['题干'] || '').trim();
  if (!stem) return 'failed';
  if (dedupe && get('SELECT id FROM question WHERE stem = ?', stem)) return 'skipped';
  const type = normalizeType(raw.type || raw['题型']);
  let subject = null;
  const sid = raw.subject_id ?? raw['科目ID'];
  if (sid && get('SELECT id FROM subject WHERE id = ?', Number(sid))) subject = get('SELECT * FROM subject WHERE id = ?', Number(sid));
  else subject = ensureSubject(raw.subject || raw.subject_code || raw.subject_name || raw['科目'] || '低压电工');
  let chapter = null;
  const cid = raw.chapter_id ?? raw['章节ID'];
  if (cid && get('SELECT id FROM chapter WHERE id = ?', Number(cid))) chapter = get('SELECT * FROM chapter WHERE id = ?', Number(cid));
  else chapter = ensureChapter(subject.id, raw.chapter || raw.chapter_name || raw['章节']);
  const options = normalizeOptions(raw.options ?? raw['选项'], type);
  const answer = normalizeAnswer(raw.answer ?? raw['答案'], type);
  if (options.length === 0 || answer.length === 0) return 'failed';
  if (answer.some((i) => i >= options.length)) return 'failed'; // 答案下标越界（导入说明约定）
  run(`INSERT INTO question (subject_id, chapter_id, type, stem, options_json, answer_json, explanation, difficulty, access_level, status)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1)`,
    subject.id, chapter.id, type, stem, JSON.stringify(options), JSON.stringify(answer),
    String(raw.explanation || raw.analysis || raw['解析'] || ''),
    normalizeDifficulty(raw.difficulty ?? raw['难度']),
    raw.access_level === 'vip' ? 'vip' : 'free');
  return 'inserted';
}

function seed() {
  for (const s of SUBJECT_SEED) {
    const subject = ensureSubject(s.name);
    s.chapters.forEach((name, i) => {
      if (!get('SELECT id FROM chapter WHERE subject_id=? AND name=?', subject.id, name)) {
        run('INSERT INTO chapter (subject_id, name, sort) VALUES (?, ?, ?)', subject.id, name, i);
      }
    });
  }
  // 题库：每次启动按 stem 去重补 seed —— data 到位后重启自动补齐，不重复
  let inserted = 0;
  if (fs.existsSync(SEED_QUESTIONS_PATH)) {
    try {
      const parsed = JSON.parse(fs.readFileSync(SEED_QUESTIONS_PATH, 'utf8'));
      const list = Array.isArray(parsed) ? parsed : (parsed.questions || parsed.list || []);
      for (const q of list) if (insertQuestionDedup(q) === 'inserted') inserted++;
      console.log(`[seed] 已读取 data/seed-questions.json（${list.length} 条），本次补入 ${inserted} 道新题（按 stem 去重）`);
    } catch (e) {
      console.error(`[seed] data/seed-questions.json 解析失败：${e.message}，改用内置示例题`);
    }
  } else {
    console.log('[seed] data/seed-questions.json 不存在，seed 内置 6 道自写示例题（标注：示例题）；data 到位后重启自动补齐');
  }
  let builtinInserted = 0;
  for (const q of BUILTIN_QUESTIONS) if (insertQuestionDedup(q) === 'inserted') builtinInserted++;
  if (builtinInserted) console.log(`[seed] 内置示例题补入 ${builtinInserted} 道`);

  const low = ensureSubject('低压电工'); const high = ensureSubject('高压电工'); const welder = ensureSubject('熔化焊接与热切割');
  if (count('course') === 0) {
    const courses = [
      ['低压电工入门精讲（示例）', low.id, '从电工基础到安全用电，适合零基础备考低压电工证。视频为公开测试流（测试源）。'],
      ['高压电工安全操作（示例）', high.id, '高压设备操作规范与安全措施讲解。视频为公开测试流（测试源）。'],
      ['熔化焊接与热切割实操基础（示例）', welder.id, '焊接基础与安全防护入门。视频为公开测试流（测试源）。'],
      ['考前冲刺：高频考点串讲（示例）', low.id, '考前一周高频考点梳理。视频为公开测试流（测试源）。'],
    ];
    courses.forEach(([title, sid, intro], i) => {
      const info = run('INSERT INTO course (title, cover_url, intro, subject_id, access_level, status, sort) VALUES (?,?,?,?,?,1,?)',
        title, '', intro, sid, 'free', i);
      const cid = Number(info.lastInsertRowid);
      ['第1讲 课程导学（测试源）', '第2讲 核心知识点（测试源）', '第3讲 例题讲解（测试源）'].forEach((t, j) => {
        run('INSERT INTO lesson (course_id, title, video_url, duration_sec, sort, access_level) VALUES (?,?,?,?,?,?)',
          cid, t, TEST_VIDEO_URL, 600 + j * 300, j, 'free');
      });
    });
  }
  if (count('live_room') === 0) {
    const live = [
      ['低压电工考前答疑（示例）', '王老师', 'live', now(), '直播答疑示例间，播放源为公开测试流（测试源）。'],
      ['高压电工专题讲座（示例）', '李老师', 'scheduled', new Date(Date.now() + 86400000).toISOString(), '预约直播示例。'],
      ['焊工安全规范回放（示例）', '张老师', 'ended', new Date(Date.now() - 86400000).toISOString(), '已结束直播示例，可看回放（测试源）。'],
    ];
    for (const [title, teacher, status, startAt, intro] of live) {
      run('INSERT INTO live_room (title, teacher, cover_url, status, start_at, play_url, intro) VALUES (?,?,?,?,?,?,?)',
        title, teacher, '', status, startAt, TEST_VIDEO_URL, intro);
    }
  }
  if (count('institution') === 0) {
    const insts = [
      ['示例职业技能培训学校', '深圳', '专注电工、焊工等特种作业培训（示例机构）。', '示例市示例区示例路 1 号', '0755-00000000'],
      ['示例安全生产培训中心', '广州', '高压/低压电工培训与考证辅导（示例机构）。', '示例市示例区示例路 2 号', '020-00000000'],
      ['示例焊工培训基地', '东莞', '焊工实操培训基地（示例机构）。', '示例市示例区示例路 3 号', '0769-00000000'],
    ];
    for (const [name, city, intro, address, phone] of insts) {
      const info = run('INSERT INTO institution (name, city, cover_url, intro, address, phone, status) VALUES (?,?,?,?,?,?,1)',
        name, city, '', intro, address, phone);
      const iid = Number(info.lastInsertRowid);
      run('INSERT INTO class_type (institution_id, name, price_fen, intro, duration_text) VALUES (?,?,?,?,?)',
        iid, '低压电工培训班（示例）', 128000, '含理论+实操培训，价格仅展示，报名走留资咨询。', '约 15 天');
      run('INSERT INTO class_type (institution_id, name, price_fen, intro, duration_text) VALUES (?,?,?,?,?)',
        iid, '高压电工培训班（示例）', 168000, '含理论+实操培训，价格仅展示，报名走留资咨询。', '约 20 天');
    }
  }
  if (count('book') === 0) {
    const books = [
      ['低压电工考试一本通（示例）', '电工通教研组', 4900, '低压电工备考教材示例，购买功能预留中。'],
      ['高压电工实操手册（示例）', '电工通教研组', 5900, '高压电工实操要点手册示例。'],
      ['焊工入门与安全（示例）', '电工通教研组', 4500, '焊工基础与安全防护示例图书。'],
      ['电工安全用电常识（示例）', '电工通教研组', 3900, '日常安全用电常识示例图书。'],
    ];
    for (const [title, author, price, intro] of books) {
      run('INSERT INTO book (title, cover_url, author, price_fen, intro, stock, status) VALUES (?,?,?,?,?,100,1)',
        title, '', author, price, intro);
    }
  }
  if (count('banner') === 0) {
    [['免费刷题，备考电工证', 'page', '/questions'], ['模拟考试限时开练', 'page', '/exams'], ['名师课程免费看', 'page', '/courses']]
      .forEach(([title, lt, lv], i) => run('INSERT INTO banner (title, image_url, link_type, link_value, sort, status) VALUES (?,?,?,?,?,1)', title, '', lt, lv, i));
  }
  if (count('shortcut') === 0) {
    [['顺序练习', '📝', 'page', '/questions?mode=sequential'], ['章节练习', '📚', 'page', '/questions?mode=chapter'],
     ['专项练习', '🎯', 'page', '/questions?mode=special'], ['模拟考试', '⏱️', 'page', '/exams'],
     ['错题本', '❌', 'page', '/questions/wrong'], ['我的收藏', '⭐', 'page', '/questions/favorites'],
     ['视频课程', '🎬', 'page', '/courses'], ['培训机构', '🏫', 'page', '/institutions']]
      .forEach(([title, icon, lt, lv], i) => run('INSERT INTO shortcut (title, icon, link_type, link_value, sort, status) VALUES (?,?,?,?,?,1)', title, icon, lt, lv, i));
  }
  if (count('article') === 0) {
    const articles = [
      ['电工证备考：先刷题还是先看课？', '学习方法', '<p>建议先用章节练习摸清薄弱点，再针对性看课程，最后用模拟考试检验。每天保持固定刷题量，错题及时复盘。</p>'],
      ['错题本的正确用法', '学习方法', '<p>做错的题会自动进入错题本。隔天重做错题，能连续做对两次再移出，记忆更牢固。</p>'],
      ['模拟考试时间分配技巧', '考试技巧', '<p>先易后难，判断题快速作答，多选题谨慎选择，留出时间检查标记题。</p>'],
      ['特种作业证换证提醒（新规）', '运营', '<p>新规取消定期复审：特种作业操作证6年一换证，有效期内不单独复审；到期前6个月参加理论培训并通过理论考试即可换证，不考实操。请提前关注证件有效期。</p>'],
      ['新规要点：高压证、低处与跨省通办', '运营', '<p>高压电工证可直接从事低压作业；电工、焊工在本职作业范围内不再重复考取高处作业证；特种作业证跨省通办，取消户籍和从业地限制，可在异地报考换证。</p>'],
    ];
    articles.forEach(([title, category, html], i) =>
      run('INSERT INTO article (title, category, content_html, sort, status) VALUES (?,?,?,?,1)', title, category, html, i));
  }
  for (const [k, v] of [['show_vip_entry', 'false'], ['show_order_entry', 'false'], ['show_activation', 'false'], ['app_version', '0.1.0']]) {
    run('INSERT OR IGNORE INTO config (key, value) VALUES (?, ?)', k, v);
  }
}

// ---------------------------------------------------------------- router
const routes = [];
function route(method, pattern, handler, opts = {}) {
  const keys = [];
  const regex = new RegExp('^' + pattern.replace(/:[a-zA-Z_]+/g, (m) => { keys.push(m.slice(1)); return '([^/]+)'; }) + '$');
  routes.push({ method, regex, keys, handler, auth: !!opts.auth, admin: !!opts.admin });
}

// ---- 账号
route('POST', '/api/auth/send-code', async (req, res) => {
  const { phone } = await readJson(req);
  if (!phone || !/^\+?\d{6,15}$/.test(String(phone).trim())) return fail(res, 400, '请输入正确的手机号');
  // 测试期标注：不发真实短信，验证码固定测试码 123456，仅写服务端日志
  console.log(`[auth] 测试期验证码：phone=${phone} code=123456（固定测试码，未发短信）`);
  ok(res, { sent: true, test_mode: true, message: '测试期验证码为固定测试码，请查看服务端日志' });
});
route('POST', '/api/auth/login', async (req, res) => {
  const { phone, code } = await readJson(req);
  if (!phone || !/^\+?\d{6,15}$/.test(String(phone).trim())) return fail(res, 400, '请输入正确的手机号');
  if (String(code) !== '123456') return fail(res, 400, '验证码错误（测试期固定测试码 123456）');
  let user = get('SELECT * FROM user WHERE phone = ?', String(phone).trim());
  if (!user) {
    const info = run('INSERT INTO user (phone, nickname, province, subject, created_at) VALUES (?,?,?,?,?)',
      String(phone).trim(), `用户${String(phone).slice(-4)}`, '', '低压电工', now());
    user = get('SELECT * FROM user WHERE id = ?', Number(info.lastInsertRowid));
  }
  ok(res, { token: signToken(user.id), user: publicUser(user) });
});
route('GET', '/api/me', (req, res, ctx) => ok(res, publicUser(ctx.user)), { auth: true });
route('PUT', '/api/me', async (req, res, ctx) => {
  const body = await readJson(req);
  const fields = ['nickname', 'province', 'subject', 'avatar_url'].filter((f) => body[f] !== undefined);
  if (fields.length) {
    run(`UPDATE user SET ${fields.map((f) => `${f} = ?`).join(', ')} WHERE id = ?`,
      ...fields.map((f) => String(body[f])), ctx.user.id);
  }
  ok(res, publicUser(get('SELECT * FROM user WHERE id = ?', ctx.user.id)));
}, { auth: true });

route('GET', '/api/me/stats', (req, res, ctx) => {
  const rawSid = ctx.url.searchParams.get('subject_id');
  let sid = null;
  if (rawSid !== null && rawSid !== '') {
    sid = Number(rawSid);
    if (!Number.isInteger(sid) || sid <= 0) return fail(res, 400, 'subject_id 不正确');
    if (!get('SELECT id FROM subject WHERE id = ?', sid)) return fail(res, 404, '科目不存在');
  }
  const uid = ctx.user.id;
  // sid 为 null 时全部科目口径：各查询的科目条件退化为恒真
  const qWhere = sid ? 'q.subject_id = ?' : '1 = 1';
  const qArgs = sid ? [sid] : [];
  const totalQuestions = get(
    `SELECT COUNT(*) AS c FROM question q WHERE q.status = 1 AND ${qWhere}`, ...qArgs).c;
  const answered = get(
    `SELECT COUNT(DISTINCT a.question_id) AS distinct_count, COUNT(*) AS answer_count,
            COALESCE(SUM(a.correct), 0) AS correct_count
     FROM answer_record a JOIN question q ON q.id = a.question_id
     WHERE a.user_id = ? AND ${qWhere}`, uid, ...qArgs);
  const wrongCount = get(
    `SELECT COUNT(*) AS c FROM wrong_book w JOIN question q ON q.id = w.question_id
     WHERE w.user_id = ? AND ${qWhere}`, uid, ...qArgs).c;
  const favoriteCount = get(
    `SELECT COUNT(*) AS c FROM favorite f JOIN question q ON q.id = f.question_id
     WHERE f.user_id = ? AND ${qWhere}`, uid, ...qArgs).c;
  const examWhere = sid ? 'AND subject_id = ?' : '';
  const examAgg = get(
    `SELECT COUNT(*) AS exam_count, MAX(score) AS best_score
     FROM exam_record WHERE user_id = ? ${examWhere}`, uid, ...qArgs);
  const latestExam = get(
    `SELECT score FROM exam_record WHERE user_id = ? ${examWhere} ORDER BY id DESC LIMIT 1`,
    uid, ...qArgs);
  const chapters = sid ? all(
    `SELECT c.id, c.name,
            (SELECT COUNT(*) FROM question q WHERE q.chapter_id = c.id AND q.status = 1) AS question_count,
            (SELECT COUNT(DISTINCT a.question_id) FROM answer_record a
               JOIN question q ON q.id = a.question_id
              WHERE a.user_id = ? AND q.chapter_id = c.id) AS answered_count
     FROM chapter c WHERE c.subject_id = ? ORDER BY c.sort, c.id`, uid, sid) : [];
  ok(res, {
    subject_id: sid,
    total_questions: totalQuestions,
    answered_questions: answered.distinct_count,
    answer_count: answered.answer_count,
    correct_count: answered.correct_count,
    accuracy: answered.answer_count > 0
      ? Math.round((answered.correct_count / answered.answer_count) * 100) : null,
    wrong_count: wrongCount,
    favorite_count: favoriteCount,
    exam_count: examAgg.exam_count,
    best_score: examAgg.best_score,
    latest_score: latestExam ? latestExam.score : null,
    chapters,
  });
}, { auth: true });
route('POST', '/api/me/reset-records', (req, res, ctx) => {
  const uid = ctx.user.id;
  let deleted;
  db.exec('BEGIN');
  try {
    deleted = {
      answers: Number(run('DELETE FROM answer_record WHERE user_id = ?', uid).changes),
      wrong: Number(run('DELETE FROM wrong_book WHERE user_id = ?', uid).changes),
      exams: Number(run('DELETE FROM exam_record WHERE user_id = ?', uid).changes),
    };
    run('DELETE FROM exam_paper WHERE user_id = ?', uid);
    db.exec('COMMIT');
  } catch (e) {
    db.exec('ROLLBACK');
    throw e;
  }
  ok(res, { deleted });
}, { auth: true });

// ---- 首页 / 运营
route('GET', '/api/home', (req, res) => {
  ok(res, {
    banners: all('SELECT * FROM banner WHERE status = 1 ORDER BY sort, id'),
    shortcuts: all('SELECT * FROM shortcut WHERE status = 1 ORDER BY sort, id'),
    recommended_courses: all('SELECT * FROM course WHERE status = 1 ORDER BY sort, id LIMIT 6'),
    articles: all('SELECT id, title, category, sort, status FROM article WHERE status = 1 ORDER BY sort, id LIMIT 6'),
  });
});
route('GET', '/api/config', (req, res) => ok(res, getConfig()));
route('GET', '/api/articles', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  const category = ctx.url.searchParams.get('category');
  const where = category ? 'WHERE status = 1 AND category = ?' : 'WHERE status = 1';
  const args = category ? [category] : [];
  const total = count('article', where, ...args);
  const list = all(`SELECT id, title, category, sort, status FROM article ${where} ORDER BY sort, id LIMIT ? OFFSET ?`, ...args, pageSize, offset);
  paged(res, ctx.url, total, list);
});
route('GET', '/api/articles/:id', (req, res, ctx) => {
  const row = get('SELECT * FROM article WHERE id = ? AND status = 1', Number(ctx.params.id));
  if (!row) return fail(res, 404, '文章不存在');
  ok(res, row);
});

// ---- 刷题
route('GET', '/api/subjects', (req, res) => {
  ok(res, all(`SELECT s.*, (SELECT COUNT(*) FROM question q WHERE q.subject_id = s.id AND q.status = 1) AS question_count
               FROM subject s ORDER BY s.id`));
});
route('GET', '/api/subjects/:id/chapters', (req, res, ctx) => {
  const sid = Number(ctx.params.id);
  if (!get('SELECT id FROM subject WHERE id = ?', sid)) return fail(res, 404, '科目不存在');
  ok(res, all(`SELECT c.*, (SELECT COUNT(*) FROM question q WHERE q.chapter_id = c.id AND q.status = 1) AS question_count
               FROM chapter c WHERE c.subject_id = ? ORDER BY c.sort, c.id`, sid));
});
route('GET', '/api/questions', (req, res, ctx) => {
  const q = ctx.url.searchParams;
  const mode = q.get('mode') || 'sequential'; // sequential|chapter|special
  const conds = ['status = 1']; const args = [];
  if (q.get('subject_id')) { conds.push('subject_id = ?'); args.push(Number(q.get('subject_id'))); }
  if (q.get('chapter_id')) { conds.push('chapter_id = ?'); args.push(Number(q.get('chapter_id'))); }
  if (q.get('type')) { conds.push('type = ?'); args.push(normalizeType(q.get('type'))); }
  if (q.get('difficulty')) { conds.push('difficulty = ?'); args.push(Number(q.get('difficulty'))); }
  if (mode === 'chapter' && !q.get('chapter_id') && !q.get('subject_id')) {
    return fail(res, 400, '章节练习需传 chapter_id（或 subject_id）');
  }
  const where = `WHERE ${conds.join(' AND ')}`;
  const total = count('question', where, ...args);
  const { pageSize, offset } = pageParams(ctx.url);
  const rows = all(`SELECT * FROM question ${where} ORDER BY id LIMIT ? OFFSET ?`, ...args, pageSize, offset);
  const user = currentUser(req);
  paged(res, ctx.url, total, rows.map((r) => mapQuestion(r, { userId: user && user.id })));
});
route('GET', '/api/questions/wrong', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  // min_wrong（高频错题）：只返回 wrong_count >= min_wrong；不传/非法时行为不变
  const minWrongRaw = ctx.url.searchParams.get('min_wrong');
  const minWrong = minWrongRaw === null ? null : parseInt(minWrongRaw, 10);
  const conds = ['w.user_id = ?']; const args = [ctx.user.id];
  if (Number.isInteger(minWrong) && minWrong > 0) { conds.push('w.wrong_count >= ?'); args.push(minWrong); }
  const where = `WHERE ${conds.join(' AND ')}`;
  const total = get(`SELECT COUNT(*) AS c FROM wrong_book w ${where}`, ...args).c;
  const rows = all(`SELECT q.*, w.wrong_count, w.last_wrong_at FROM wrong_book w
                    JOIN question q ON q.id = w.question_id
                    ${where} ORDER BY w.last_wrong_at DESC LIMIT ? OFFSET ?`, ...args, pageSize, offset);
  paged(res, ctx.url, total, rows.map((r) => mapQuestion(r, { userId: ctx.user.id })));
}, { auth: true });
route('GET', '/api/questions/favorites', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  const total = count('favorite', 'WHERE user_id = ?', ctx.user.id);
  const rows = all(`SELECT q.* FROM favorite f JOIN question q ON q.id = f.question_id
                    WHERE f.user_id = ? ORDER BY f.created_at DESC LIMIT ? OFFSET ?`, ctx.user.id, pageSize, offset);
  paged(res, ctx.url, total, rows.map((r) => mapQuestion(r, { userId: ctx.user.id })));
}, { auth: true });
route('POST', '/api/answers', async (req, res, ctx) => {
  const body = await readJson(req);
  const question = get('SELECT * FROM question WHERE id = ? AND status = 1', Number(body.question_id));
  if (!question) return fail(res, 404, '题目不存在');
  const chosen = normalizeChosen(body.chosen, question.type);
  const answer = safeParse(question.answer_json, []);
  const correct = isCorrect(chosen, answer, question.type);
  run('INSERT INTO answer_record (user_id, question_id, chosen_json, correct, mode, created_at) VALUES (?,?,?,?,?,?)',
    ctx.user.id, question.id, JSON.stringify(chosen), correct ? 1 : 0, String(body.mode || ''), now());
  if (!correct) {
    run(`INSERT INTO wrong_book (user_id, question_id, wrong_count, last_wrong_at) VALUES (?,?,1,?)
         ON CONFLICT(user_id, question_id) DO UPDATE SET wrong_count = wrong_count + 1, last_wrong_at = excluded.last_wrong_at`,
      ctx.user.id, question.id, now());
  } else {
    // 答对视为已掌握，移出错题本
    run('DELETE FROM wrong_book WHERE user_id = ? AND question_id = ?', ctx.user.id, question.id);
  }
  ok(res, { correct, answer, explanation: question.explanation });
}, { auth: true });
route('POST', '/api/favorites/:question_id', (req, res, ctx) => {
  const qid = Number(ctx.params.question_id);
  if (!get('SELECT id FROM question WHERE id = ?', qid)) return fail(res, 404, '题目不存在');
  const exists = get('SELECT 1 AS x FROM favorite WHERE user_id = ? AND question_id = ?', ctx.user.id, qid);
  if (exists) { run('DELETE FROM favorite WHERE user_id = ? AND question_id = ?', ctx.user.id, qid); return ok(res, { favorited: false }); }
  run('INSERT INTO favorite (user_id, question_id, created_at) VALUES (?,?,?)', ctx.user.id, qid, now());
  ok(res, { favorited: true });
}, { auth: true });

route('POST', '/api/corrections', async (req, res, ctx) => {
  const body = await readJson(req);
  const qid = Number(body.question_id);
  const content = String(body.content || '').trim();
  if (!qid || !get('SELECT id FROM question WHERE id = ?', qid)) return fail(res, 404, '题目不存在');
  if (!content) return fail(res, 400, '请填写纠错内容');
  if (content.length > 1000) return fail(res, 400, '纠错内容不能超过 1000 字');
  const info = run('INSERT INTO correction (user_id, question_id, content, created_at) VALUES (?,?,?,?)',
    ctx.user.id, qid, content, now());
  ok(res, { id: Number(info.lastInsertRowid), question_id: qid, created_at: now() });
}, { auth: true });

// ---- 模拟考试
route('POST', '/api/exams/paper', async (req, res, ctx) => {
  const body = await readJson(req);
  const sid = Number(body.subject_id);
  if (!sid || !get('SELECT id FROM subject WHERE id = ?', sid)) return fail(res, 400, '请选择科目');
  // 组卷规则：100 题（池子不足取全部），判断:单选 ≈ 40:60 分池抽取，
  // 某类不足用剩余题（另一类/多选）补足，总数凑满 min(100, 池子题数)
  const pool = all('SELECT * FROM question WHERE subject_id = ? AND status = 1 ORDER BY RANDOM()', sid);
  if (pool.length === 0) return fail(res, 400, '该科目暂无题目，无法组卷');
  const targetTotal = Math.min(100, pool.length);
  const judgeTarget = Math.round(targetTotal * 0.4);
  const singleTarget = targetTotal - judgeTarget;
  const byType = { judge: [], single: [], multi: [], other: [] };
  for (const q of pool) (byType[q.type] || byType.other).push(q);
  const picked = [
    ...byType.judge.slice(0, judgeTarget),
    ...byType.single.slice(0, singleTarget),
  ];
  if (picked.length < targetTotal) {
    const pickedIds = new Set(picked.map((q) => q.id));
    for (const q of pool) { // pool 已随机序，剩余题依次补足
      if (picked.length >= targetTotal) break;
      if (!pickedIds.has(q.id)) picked.push(q);
    }
  }
  // 打乱题序，避免判断/单选分段出现
  for (let i = picked.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [picked[i], picked[j]] = [picked[j], picked[i]];
  }
  const composition = { judge: 0, single: 0, multi: 0 };
  for (const q of picked) if (composition[q.type] !== undefined) composition[q.type]++;
  const info = run('INSERT INTO exam_paper (user_id, subject_id, question_ids_json, created_at) VALUES (?,?,?,?)',
    ctx.user.id, sid, JSON.stringify(picked.map((q) => q.id)), now());
  ok(res, {
    paper_id: Number(info.lastInsertRowid), subject_id: sid,
    questions: picked.map((q) => mapQuestion(q, { withAnswer: false })), // 模考不带答案/解析
    question_count: picked.length,
    composition,
    // 100 题 120 分钟；池子少时按题数比例，不少于 30 分钟
    duration_sec: Math.max(1800, Math.round((picked.length / 100) * 7200)),
    pass_score: 80, total: 100,
  });
}, { auth: true });
route('POST', '/api/exams/submit', async (req, res, ctx) => {
  const body = await readJson(req);
  const paper = get('SELECT * FROM exam_paper WHERE id = ? AND user_id = ?', Number(body.paper_id), ctx.user.id);
  if (!paper) return fail(res, 404, '试卷不存在');
  if (paper.submitted) return fail(res, 400, '该试卷已交卷，不能重复提交');
  const qids = safeParse(paper.question_ids_json, []);
  const answers = body.answers || {};
  let correctCount = 0;
  const detail = qids.map((qid) => {
    const q = get('SELECT * FROM question WHERE id = ?', qid);
    const chosen = normalizeChosen(answers[qid] ?? answers[String(qid)], q ? q.type : 'single');
    const answer = q ? safeParse(q.answer_json, []) : [];
    const correct = q ? isCorrect(chosen, answer, q.type) : false;
    if (correct) correctCount++;
    if (q && !correct) {
      run(`INSERT INTO wrong_book (user_id, question_id, wrong_count, last_wrong_at) VALUES (?,?,1,?)
           ON CONFLICT(user_id, question_id) DO UPDATE SET wrong_count = wrong_count + 1, last_wrong_at = excluded.last_wrong_at`,
        ctx.user.id, qid, now());
    }
    return { question_id: qid, chosen, correct, answer, explanation: q ? q.explanation : '' };
  });
  const total = 100;
  const score = qids.length ? Math.round((correctCount / qids.length) * 100) : 0;
  const duration = Math.max(0, Number(body.duration_sec) || 0);
  run('UPDATE exam_paper SET submitted = 1 WHERE id = ?', paper.id);
  const info = run(`INSERT INTO exam_record (user_id, subject_id, score, total, correct_count, duration_sec, detail_json, created_at)
                    VALUES (?,?,?,?,?,?,?,?)`,
    ctx.user.id, paper.subject_id, score, total, correctCount, duration, JSON.stringify(detail), now());
  ok(res, {
    record_id: Number(info.lastInsertRowid), score, total,
    correct_count: correctCount, question_count: qids.length,
    passed: score >= 80, pass_score: 80, detail,
  });
}, { auth: true });
route('GET', '/api/exams/records', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  const total = count('exam_record', 'WHERE user_id = ?', ctx.user.id);
  const list = all(`SELECT id, user_id, subject_id, score, total, correct_count, duration_sec, created_at
                    FROM exam_record WHERE user_id = ? ORDER BY id DESC LIMIT ? OFFSET ?`, ctx.user.id, pageSize, offset);
  paged(res, ctx.url, total, list);
}, { auth: true });
route('GET', '/api/exams/ranking', (req, res, ctx) => {
  const sid = ctx.url.searchParams.get('subject_id');
  const where = sid ? 'WHERE e.subject_id = ?' : '';
  const args = sid ? [Number(sid)] : [];
  const rows = all(`SELECT u.nickname, MAX(e.score) AS score, COUNT(*) AS exam_count, MAX(e.created_at) AS last_at
                    FROM exam_record e JOIN user u ON u.id = e.user_id ${where}
                    GROUP BY e.user_id ORDER BY score DESC, last_at ASC LIMIT 50`, ...args);
  // 脱敏昵称：只留首字 + **
  const list = rows.map((r, i) => ({
    rank: i + 1,
    nickname: r.nickname ? `${String(r.nickname)[0]}**` : '学员**',
    score: r.score, exam_count: r.exam_count,
  }));
  const { pageSize, offset } = pageParams(ctx.url);
  paged(res, ctx.url, list.length, list.slice(offset, offset + pageSize));
});

// ---- 课程 / 直播
route('GET', '/api/courses', (req, res, ctx) => {
  const sid = ctx.url.searchParams.get('subject_id');
  const where = sid ? 'WHERE status = 1 AND subject_id = ?' : 'WHERE status = 1';
  const args = sid ? [Number(sid)] : [];
  const { pageSize, offset } = pageParams(ctx.url);
  const total = count('course', where, ...args);
  const list = all(`SELECT c.*, (SELECT COUNT(*) FROM lesson l WHERE l.course_id = c.id) AS lesson_count
                    FROM course c ${where.replace('status', 'c.status').replace('subject_id', 'c.subject_id')}
                    ORDER BY c.sort, c.id LIMIT ? OFFSET ?`, ...args, pageSize, offset);
  paged(res, ctx.url, total, list);
});
route('GET', '/api/courses/:id', (req, res, ctx) => {
  const course = get('SELECT * FROM course WHERE id = ? AND status = 1', Number(ctx.params.id));
  if (!course) return fail(res, 404, '课程不存在');
  course.lessons = all('SELECT * FROM lesson WHERE course_id = ? ORDER BY sort, id', course.id);
  ok(res, course);
});
route('GET', '/api/live-rooms', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  const total = count('live_room');
  const list = all(`SELECT * FROM live_room ORDER BY CASE status WHEN 'live' THEN 0 WHEN 'scheduled' THEN 1 ELSE 2 END, start_at
                    LIMIT ? OFFSET ?`, pageSize, offset);
  paged(res, ctx.url, total, list);
});
route('GET', '/api/live-rooms/:id', (req, res, ctx) => {
  const row = get('SELECT * FROM live_room WHERE id = ?', Number(ctx.params.id));
  if (!row) return fail(res, 404, '直播间不存在');
  ok(res, row);
});

// ---- 机构 / 图书 / 留资
route('GET', '/api/institutions', (req, res, ctx) => {
  const city = ctx.url.searchParams.get('city');
  const where = city ? 'WHERE status = 1 AND city = ?' : 'WHERE status = 1';
  const args = city ? [city] : [];
  const { pageSize, offset } = pageParams(ctx.url);
  paged(res, ctx.url, count('institution', where, ...args),
    all(`SELECT * FROM institution ${where} ORDER BY id LIMIT ? OFFSET ?`, ...args, pageSize, offset));
});
route('GET', '/api/institutions/:id', (req, res, ctx) => {
  const row = get('SELECT * FROM institution WHERE id = ? AND status = 1', Number(ctx.params.id));
  if (!row) return fail(res, 404, '机构不存在');
  row.class_types = all('SELECT * FROM class_type WHERE institution_id = ? ORDER BY id', row.id);
  ok(res, row);
});
route('POST', '/api/leads', async (req, res, ctx) => {
  const body = await readJson(req);
  if (!body.name || !body.phone) return fail(res, 400, '请填写姓名和手机号');
  if (!/^\+?\d{6,15}$/.test(String(body.phone).trim())) return fail(res, 400, '请输入正确的手机号');
  if (body.institution_id && !get('SELECT id FROM institution WHERE id = ?', Number(body.institution_id))) {
    return fail(res, 400, '机构不存在');
  }
  const info = run('INSERT INTO lead (user_id, institution_id, class_type_id, name, phone, note, created_at) VALUES (?,?,?,?,?,?,?)',
    ctx.user.id, body.institution_id ? Number(body.institution_id) : null,
    body.class_type_id ? Number(body.class_type_id) : null,
    String(body.name), String(body.phone), String(body.note || ''), now());
  ok(res, { id: Number(info.lastInsertRowid), created_at: now() });
}, { auth: true });
route('GET', '/api/books', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  paged(res, ctx.url, count('book', 'WHERE status = 1'),
    all('SELECT * FROM book WHERE status = 1 ORDER BY id LIMIT ? OFFSET ?', pageSize, offset));
});
route('GET', '/api/books/:id', (req, res, ctx) => {
  const row = get('SELECT * FROM book WHERE id = ? AND status = 1', Number(ctx.params.id));
  if (!row) return fail(res, 404, '图书不存在');
  ok(res, row);
});

// ---- 付费预留（一期恒放行 / 空列表，启用步骤见契约）
route('GET', '/api/entitlement/check', (req, res) => ok(res, { allowed: true, reason: 'free_period' }));
route('GET', '/api/products', (req, res, ctx) => paged(res, ctx.url, 0, []));
route('GET', '/api/orders', (req, res, ctx) => paged(res, ctx.url, 0, []), { auth: true });
route('GET', '/api/health', (req, res) => ok(res, { status: 'up', time: now() }));

// ---------------------------------------------------------------- 后台管理
// 通用 CRUD：字段白名单 + 类型强制转换。status 统一整数（1 上架/启用，0 下架/停用），
// live_room.status 为枚举字符串（scheduled|live|ended，契约定义）。
const ADMIN_RESOURCES = {
  questions: { table: 'question', fields: { subject_id: 'int', chapter_id: 'int', type: 'str', stem: 'str', options: 'json', answer: 'json', explanation: 'str', difficulty: 'int', access_level: 'str', status: 'int' }, required: ['subject_id', 'stem'] },
  courses: { table: 'course', fields: { title: 'str', cover_url: 'str', intro: 'str', subject_id: 'int', access_level: 'str', status: 'int', sort: 'int' }, required: ['title'] },
  lessons: { table: 'lesson', fields: { course_id: 'int', title: 'str', video_url: 'str', duration_sec: 'int', sort: 'int', access_level: 'str' }, required: ['course_id', 'title'] },
  institutions: { table: 'institution', fields: { name: 'str', city: 'str', cover_url: 'str', intro: 'str', address: 'str', phone: 'str', status: 'int' }, required: ['name'] },
  'class-types': { table: 'class_type', fields: { institution_id: 'int', name: 'str', price_fen: 'int', intro: 'str', duration_text: 'str' }, required: ['institution_id', 'name'] },
  books: { table: 'book', fields: { title: 'str', cover_url: 'str', author: 'str', price_fen: 'int', intro: 'str', stock: 'int', status: 'int' }, required: ['title'] },
  banners: { table: 'banner', fields: { title: 'str', image_url: 'str', link_type: 'str', link_value: 'str', sort: 'int', status: 'int' }, required: [] },
  shortcuts: { table: 'shortcut', fields: { title: 'str', icon: 'str', link_type: 'str', link_value: 'str', sort: 'int', status: 'int' }, required: [] },
  articles: { table: 'article', fields: { title: 'str', category: 'str', content_html: 'str', sort: 'int', status: 'int' }, required: ['title'] },
  'live-rooms': { table: 'live_room', fields: { title: 'str', teacher: 'str', cover_url: 'str', status: 'str', start_at: 'str', play_url: 'str', intro: 'str' }, required: ['title'] },
};
const COLUMN_OF = { options: 'options_json', answer: 'answer_json' };

function coerceAdminValue(field, kind, value) {
  if (value === null || value === undefined || value === '') return kind === 'int' ? null : '';
  if (kind === 'int') {
    if (value === 'published' || value === 'enabled' || value === true) return 1;
    if (value === 'draft' || value === 'disabled' || value === false) return 0;
    const n = Number(value);
    return Number.isFinite(n) ? Math.trunc(n) : null;
  }
  if (kind === 'json') return JSON.stringify(Array.isArray(value) ? value : safeParse(String(value), []));
  return String(value);
}
function adminRowOut(resource, row) {
  if (!row) return row;
  if (resource === 'questions') {
    const { options_json, answer_json, ...rest } = row;
    return { ...rest, options: safeParse(options_json, []), answer: safeParse(answer_json, []) };
  }
  return row;
}

for (const [resource, spec] of Object.entries(ADMIN_RESOURCES)) {
  route('GET', `/api/admin/${resource}`, (req, res, ctx) => {
    const conds = []; const args = [];
    for (const [k, v] of ctx.url.searchParams.entries()) {
      if (['page', 'pageSize', 'q'].includes(k)) continue;
      const col = COLUMN_OF[k] || k;
      if (Object.prototype.hasOwnProperty.call(spec.fields, k) || k === 'id') { conds.push(`${col} = ?`); args.push(v); }
    }
    const q = ctx.url.searchParams.get('q');
    if (q) {
      const textCols = Object.entries(spec.fields).filter(([, kind]) => kind === 'str').map(([f]) => f);
      if (textCols.length) { conds.push(`(${textCols.map((c) => `${c} LIKE ?`).join(' OR ')})`); textCols.forEach(() => args.push(`%${q}%`)); }
    }
    const where = conds.length ? `WHERE ${conds.join(' AND ')}` : '';
    const { pageSize, offset } = pageParams(ctx.url);
    const order = spec.fields.sort ? 'ORDER BY sort, id' : 'ORDER BY id DESC';
    const list = all(`SELECT * FROM ${spec.table} ${where} ${order} LIMIT ? OFFSET ?`, ...args, pageSize, offset)
      .map((r) => adminRowOut(resource, r));
    paged(res, ctx.url, count(spec.table, where, ...args), list);
  }, { admin: true });

  route('POST', `/api/admin/${resource}`, async (req, res) => {
    const body = await readJson(req);
    for (const f of spec.required) if (body[f] === undefined || body[f] === '') return fail(res, 400, `缺少必填字段 ${f}`);
    const cols = []; const vals = [];
    for (const [field, kind] of Object.entries(spec.fields)) {
      if (body[field] === undefined) continue;
      cols.push(COLUMN_OF[field] || field);
      vals.push(coerceAdminValue(field, kind, body[field]));
    }
    if (resource === 'questions') { // 题型/答案归一化，与导入共用规则
      const type = normalizeType(body.type);
      const set = (col, val) => { const i = cols.indexOf(col); if (i >= 0) vals[i] = val; else { cols.push(col); vals.push(val); } };
      set('type', type);
      set('options_json', JSON.stringify(normalizeOptions(body.options, type)));
      set('answer_json', JSON.stringify(normalizeAnswer(body.answer, type)));
    }
    if (!cols.length) return fail(res, 400, '没有可写入的字段');
    const info = run(`INSERT INTO ${spec.table} (${cols.join(', ')}) VALUES (${cols.map(() => '?').join(', ')})`, ...vals);
    ok(res, adminRowOut(resource, get(`SELECT * FROM ${spec.table} WHERE id = ?`, Number(info.lastInsertRowid))));
  }, { admin: true });

  route('PUT', `/api/admin/${resource}/:id`, async (req, res, ctx) => {
    const id = Number(ctx.params.id);
    if (!get(`SELECT id FROM ${spec.table} WHERE id = ?`, id)) return fail(res, 404, '记录不存在');
    const body = await readJson(req);
    const sets = []; const vals = [];
    for (const [field, kind] of Object.entries(spec.fields)) {
      if (body[field] === undefined) continue;
      let v = coerceAdminValue(field, kind, body[field]);
      if (resource === 'questions' && field === 'type') v = normalizeType(body.type);
      if (resource === 'questions' && field === 'options') v = JSON.stringify(normalizeOptions(body.options, normalizeType(body.type || 'single')));
      if (resource === 'questions' && field === 'answer') v = JSON.stringify(normalizeAnswer(body.answer, normalizeType(body.type || 'single')));
      sets.push(`${COLUMN_OF[field] || field} = ?`); vals.push(v);
    }
    if (!sets.length) return fail(res, 400, '没有可更新的字段');
    run(`UPDATE ${spec.table} SET ${sets.join(', ')} WHERE id = ?`, ...vals, id);
    ok(res, adminRowOut(resource, get(`SELECT * FROM ${spec.table} WHERE id = ?`, id)));
  }, { admin: true });

  route('DELETE', `/api/admin/${resource}/:id`, (req, res, ctx) => {
    const info = run(`DELETE FROM ${spec.table} WHERE id = ?`, Number(ctx.params.id));
    if (!info.changes) return fail(res, 404, '记录不存在');
    ok(res, { deleted: true });
  }, { admin: true });
}

// ---- CSV 题库导入（文本 body；表头兼容中英文，选项用 | 分隔，答案如 A / AC / 正确）
function parseCsv(text) {
  const rows = []; let row = []; let cell = ''; let inQuotes = false;
  const src = text.replace(/^\uFEFF/, '');
  for (let i = 0; i < src.length; i++) {
    const ch = src[i];
    if (inQuotes) {
      if (ch === '"' && src[i + 1] === '"') { cell += '"'; i++; }
      else if (ch === '"') inQuotes = false;
      else cell += ch;
    } else if (ch === '"') inQuotes = true;
    else if (ch === ',') { row.push(cell); cell = ''; }
    else if (ch === '\n' || ch === '\r') {
      if (ch === '\r' && src[i + 1] === '\n') i++;
      row.push(cell); cell = '';
      if (row.some((c) => c.trim() !== '')) rows.push(row);
      row = [];
    } else cell += ch;
  }
  row.push(cell);
  if (row.some((c) => c.trim() !== '')) rows.push(row);
  return rows;
}
route('POST', '/api/admin/questions/import', async (req, res) => {
  const text = await readBody(req);
  // 兼容两种 body：CSV 纯文本，或 JSON {csv: "..."}
  let csvText = text;
  if (text.trim().startsWith('{')) {
    try { csvText = JSON.parse(text).csv || ''; } catch { return fail(res, 400, 'CSV 内容解析失败'); }
  }
  const rows = parseCsv(csvText);
  if (rows.length < 2) return fail(res, 400, 'CSV 至少需要表头 + 1 行数据');
  const headers = rows[0].map((h) => h.trim());
  let imported = 0; let failed = 0; const errors = [];
  rows.slice(1).forEach((cells, idx) => {
    const raw = {};
    headers.forEach((h, i) => { raw[h] = (cells[i] || '').trim(); });
    // option_a..option_d 分列写法合并为 options
    const optCols = ['option_a', 'option_b', 'option_c', 'option_d', 'option_e', 'option_f']
      .map((k) => raw[k]).filter((v) => v);
    if (optCols.length && !raw.options && !raw['选项']) raw.options = optCols;
    try {
      const result = insertQuestionDedup(raw, false); // CSV 导入不去重（data/导入说明）
      if (result === 'inserted') imported++;
      else { failed++; errors.push(`第 ${idx + 2} 行：题干/选项/答案不完整或答案下标越界`); }
    } catch (e) { failed++; errors.push(`第 ${idx + 2} 行：${e.message}`); }
  });
  ok(res, { imported, failed, errors });
}, { admin: true });

route('GET', '/api/admin/users', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  paged(res, ctx.url, count('user'),
    all('SELECT * FROM user ORDER BY id DESC LIMIT ? OFFSET ?', pageSize, offset).map(publicUser));
}, { admin: true });
route('GET', '/api/admin/corrections', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  const list = all(`SELECT c.*, u.phone AS user_phone, u.nickname AS user_nickname, q.stem AS question_stem
                    FROM correction c
                    LEFT JOIN user u ON u.id = c.user_id
                    LEFT JOIN question q ON q.id = c.question_id
                    ORDER BY c.id DESC LIMIT ? OFFSET ?`, pageSize, offset);
  paged(res, ctx.url, count('correction'), list);
}, { admin: true });
route('GET', '/api/admin/leads', (req, res, ctx) => {
  const { pageSize, offset } = pageParams(ctx.url);
  const list = all(`SELECT l.*, i.name AS institution_name, c.name AS class_type_name
                    FROM lead l LEFT JOIN institution i ON i.id = l.institution_id
                    LEFT JOIN class_type c ON c.id = l.class_type_id
                    ORDER BY l.id DESC LIMIT ? OFFSET ?`, pageSize, offset);
  paged(res, ctx.url, count('lead'), list);
}, { admin: true });
route('GET', '/api/admin/config', (req, res) => ok(res, getConfig()), { admin: true });
route('PUT', '/api/admin/config', async (req, res) => {
  const body = await readJson(req);
  for (const [k, v] of Object.entries(body)) {
    if (!/^[a-z0-9_]+$/i.test(k)) continue;
    run('INSERT INTO config (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      k, typeof v === 'boolean' ? String(v) : String(v));
  }
  ok(res, getConfig());
}, { admin: true });
route('GET', '/api/admin/stats', (req, res) => ok(res, {
  users: count('user'), questions: count('question'), courses: count('course'),
  leads: count('lead'), exams: count('exam_record'),
  institutions: count('institution'), books: count('book'), articles: count('article'),
  live_rooms: count('live_room'), answers: count('answer_record'), favorites: count('favorite'),
}), { admin: true });

// ---------------------------------------------------------------- 静态托管 /admin
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png', '.ico': 'image/x-icon' };
function serveAdmin(req, res, url) {
  let rel = decodeURIComponent(url.pathname.replace(/^\/admin\/?/, '')) || 'index.html';
  const filePath = path.normalize(path.join(ADMIN_DIR, rel));
  if (!filePath.startsWith(ADMIN_DIR)) return fail(res, 403, '禁止访问');
  fs.readFile(filePath, (err, data) => {
    if (err) return fail(res, 404, '后台页面不存在');
    res.writeHead(200, { 'Content-Type': MIME[path.extname(filePath)] || 'application/octet-stream' });
    res.end(data);
  });
}

// ---------------------------------------------------------------- server
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  try {
    if (req.method === 'OPTIONS') return send(res, 204, 0, 'ok', null);
    if (url.pathname === '/') { res.writeHead(302, { Location: '/admin' }); return res.end(); }
    if (url.pathname === '/admin' || url.pathname.startsWith('/admin/')) return serveAdmin(req, res, url);
    for (const r of routes) {
      if (r.method !== req.method) continue;
      const m = url.pathname.match(r.regex);
      if (!m) continue;
      const params = {};
      r.keys.forEach((k, i) => { params[k] = decodeURIComponent(m[i + 1]); });
      const ctx = { url, params, user: null };
      if (r.admin && req.headers['x-admin-token'] !== ADMIN_TOKEN) return fail(res, 401, '后台 token 无效');
      if (r.auth) {
        ctx.user = currentUser(req);
        if (!ctx.user) return fail(res, 401, '请先登录');
      }
      return await r.handler(req, res, ctx);
    }
    return fail(res, 404, '接口不存在');
  } catch (e) {
    console.error('[error]', req.method, url.pathname, e);
    if (!res.headersSent) fail(res, e.status || 500, e.status ? e.message : '服务器内部错误');
  }
});

seed();
server.listen(PORT, () => {
  console.log(`电工通后端已启动：http://localhost:${PORT}（后台 http://localhost:${PORT}/admin）`);
  console.log(`[测试期警告] 验证码为固定测试码 123456；ADMIN_TOKEN=${ADMIN_TOKEN === 'admin123' ? 'admin123（默认值，上线前务必用 env ADMIN_TOKEN 修改）' : '已由 env 设置'}；视频为公开测试流`);
});
