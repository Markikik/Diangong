# 电工通后端（server/）+ 后台（../admin/）

Node 24 零依赖：内置 `http` + `node:sqlite`，无 npm 依赖、无构建步骤。
接口契约见 `../docs/API契约.md`，本目录只实现契约。

## 启动

```bash
node server/index.js          # 默认 http://localhost:8787，后台 http://localhost:8787/admin
```

首次启动自动建表并 seed：科目（低压/高压/焊工）+ 章节、示例课程/课时/直播/机构/班型/
图书/banner/快捷入口/文章（自创示例数据，视频为公开测试流
`https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8`，已标注测试源）。
题库每次启动从 `../data/seed-questions.json` 按题干去重补齐；该文件不存在时
seed 内置 6 道自写示例题并在日志标注，data 到位后重启自动补齐、不重复。
数据库文件默认 `server/diangong.db`（SQLite，WAL）。

## 环境变量

| 变量 | 默认 | 说明 |
|---|---|---|
| `PORT` | `8787` | 监听端口 |
| `ADMIN_TOKEN` | `admin123` | 后台 token（请求头 `X-Admin-Token`）。**测试期默认值，启动日志会警告，上线前务必修改** |
| `TOKEN_SECRET` | 开发默认值 | 用户 token 的 HMAC 密钥，上线前修改 |
| `DB_PATH` | `server/diangong.db` | SQLite 文件路径 |

## 测试码说明（测试期标注）

- `POST /api/auth/send-code` 不发真实短信：验证码固定测试码 **`123456`**，只写服务端日志。
- 登录：`POST /api/auth/login {phone, code:"123456"}`，手机号不存在自动注册。
- 后台默认 token `admin123`（见上）。
- 付费仅预留：`GET /api/entitlement/check` 恒返回 `{allowed:true, reason:"free_period"}`，
  `GET /api/products` / `GET /api/orders` 一期为空列表。启用步骤见契约「付费预留启用说明」。

## 通用约定（实现口径）

- 响应信封 `{code, message, data}`，成功 `code=0`，错误 `code`=HTTP 状态码、message 给用户看。
- 鉴权 `Authorization: Bearer <token>`；公开接口免登录，需登录接口无 token 返回 401。
- 分页 `?page=1&pageSize=20`，data 为 `{list, total, page, pageSize}`。
  列表类接口（questions/wrong/favorites/articles/courses/live-rooms/institutions/books/
  exams/records/exams/ranking/products/orders 及全部 admin 列表）均返回分页对象；
  `GET /api/subjects`、`GET /api/subjects/:id/chapters` 与 `/api/home` 子列表返回数组。
- 时间 ISO 字符串，ID 整数自增。`status` 除直播间外为整数（1 上架/启用，0 下架/停用）；
  直播间 status 为 `scheduled|live|ended`。
- 题目对象：`{id, subject_id, chapter_id, type, stem, options[], answer[], explanation,
  difficulty, access_level, status, favorited?}`。`answer` 为**选项下标数组**（与 data/ 导入约定
  一致：0=A/正确，1=B/错误）；options 不带 `A.` 前缀。练习接口带 answer+explanation
  （一期本地判分，契约标注）；模考组卷不带答案。`chosen` 推荐传下标数组 `[0,2]`，
  服务端也兼容 `"A"` / `["A","C"]` / `"AC"` / `"0,2"` / 判断题 `true`/`"正确"` 并归一化判分。
- 科目码：`dydg`=低压电工、`gydg`=高压电工、`hg`=焊工（与 data/ 一致）。
- 答错自动进错题本（wrong_count 累加）；之后答对移出错题本。模考答错同样进错题本。
- 模考满分 100（按答对比例折算），`pass_score=60`，`duration_sec=max(300, 题数×60)`，
  组卷最多 100 题随机抽取；同一试卷不可重复交卷。排行榜按用户最高分、昵称脱敏（首字+`**`）。

## 接口清单

### 账号
- `POST /api/auth/send-code {phone}`
- `POST /api/auth/login {phone, code}` → `{token, user}`
- `GET /api/me` / `PUT /api/me {nickname, province, subject, avatar_url}`（需登录）

### 首页 / 运营
- `GET /api/home` → `{banners, shortcuts, recommended_courses, articles}`
- `GET /api/config` → `{show_vip_entry, show_order_entry, show_activation, app_version}`
- `GET /api/articles?category=&page=&pageSize=` / `GET /api/articles/:id`

### 刷题 / 模考
- `GET /api/subjects`（含 question_count）
- `GET /api/subjects/:id/chapters`（含每章 question_count）
- `GET /api/questions?subject_id=&chapter_id=&mode=sequential|chapter|special&type=&difficulty=&page=&pageSize=`
- `GET /api/questions/wrong` / `GET /api/questions/favorites`（需登录，分页）
- `POST /api/answers {question_id, chosen, mode}` → `{correct, answer, explanation}`（需登录）
- `POST /api/favorites/:question_id` → `{favorited}`（需登录，切换）
- `POST /api/exams/paper {subject_id}` → `{paper_id, questions[无答案], duration_sec, pass_score, total}`（需登录）
- `POST /api/exams/submit {paper_id, answers:{qid:chosen}, duration_sec}` → `{score, total, correct_count, passed, detail}`（需登录）
- `GET /api/exams/records`（需登录，分页）/ `GET /api/exams/ranking?subject_id=`（分页，脱敏）

### 课程 / 直播 / 机构 / 图书
- `GET /api/courses?subject_id=` / `GET /api/courses/:id`（含 lessons）
- `GET /api/live-rooms` / `GET /api/live-rooms/:id`
- `GET /api/institutions?city=` / `GET /api/institutions/:id`（含 class_types）
- `POST /api/leads {institution_id, class_type_id, name, phone, note}`（需登录）
- `GET /api/books` / `GET /api/books/:id`（购买预留，无下单接口）

### 付费预留
- `GET /api/entitlement/check?resource_type=&resource_id=` → 恒 `{allowed:true, reason:"free_period"}`
- `GET /api/products` → 空分页列表
- `GET /api/orders` → 空分页列表（需登录）

### 后台管理（头 `X-Admin-Token`）
- CRUD：`GET/POST /api/admin/{questions|courses|lessons|institutions|class-types|books|banners|shortcuts|articles|live-rooms}`，
  `PUT/DELETE /api/admin/<resource>/:id`；列表支持 `page/pageSize`、字段等值过滤与 `q` 关键词搜索。
  题目写入时 `options`/`answer` 传数组，后端归一化。
- `POST /api/admin/questions/import`：CSV 文本 body（或 JSON `{csv}`）→ `{imported, failed, errors}`。
  表头为 data/ 模板格式 `subject_code,chapter,type,stem,options,answer,explanation,difficulty`
  （也兼容中文表头）；subject_code=`dydg|gydg|hg`，选项 `|` 分隔（或 option_a..option_d 分列），
  答案为选项下标（`2` / `0,2`，越界行计失败），题型 `single|multi|judge`；
  按 data/导入说明，导入不去重（seed 补齐才按题干去重）。
- `GET /api/admin/users` / `GET /api/admin/leads`（含机构/班型名）/ `GET|PUT /api/admin/config`
- `GET /api/admin/stats` → `{users, questions, courses, leads, exams, ...}`

### 其他
- `GET /api/health`；`GET /` 跳转 `/admin`；`/admin` 静态托管后台 Web（原生 HTML/CSS/JS）。

## 后台 Web

打开 `http://localhost:8787/admin`，输入 token 登录。功能：概览 stats、题库/课程/课时/
机构/班型/图书/Banner/快捷入口/文章/直播的列表+搜索+分页+新增+编辑+删除、
题库 CSV 导入（选文件读文本后 POST，可下载模板）、用户查看、留资查看、运营开关配置。
所有控件均真实调用上述接口。
