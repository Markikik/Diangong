# 电工考试 App 接口契约（v0.1.0）

品牌暂定「电工通」（自创名，可改）。包名 com.diangong.app，版本 0.1.0。
全部免费服务；付费仅预留（见 §付费预留）。

## 通用约定
- Base URL：App 内可配置，默认 `http://135.126.194.119:8787`（测试后端，真机可直连）；App 内可改，错误页有服务器设置入口。
- 响应信封：`{ "code": 0, "message": "ok", "data": ... }`，code!=0 为错误，message 给用户看。
- 鉴权：登录返回 token，请求头 `Authorization: Bearer <token>`。公开接口（首页配置、课程/机构/图书列表、题库章节）免登录；答题记录/错题/收藏/成绩/留资/个人中心需登录。
- 分页：`?page=1&pageSize=20`，data 为 `{list,total,page,pageSize}`。
- 时间：ISO 字符串。ID：整数自增。

## 数据模型（后端表）
- user(id, phone, nickname, avatar_url, province, subject, created_at)
- subject(id, name, code)  // 低压电工/高压电工/焊工
- chapter(id, subject_id, name, sort)
- question(id, subject_id, chapter_id, type[single|multi|judge], stem, options_json, answer_json, explanation, difficulty, access_level[free|vip], status)
- answer_record(id, user_id, question_id, chosen_json, correct, mode, created_at)
- wrong_book(user_id, question_id, wrong_count, last_wrong_at)  PK(user_id,question_id)
- favorite(user_id, question_id, created_at) PK(user_id,question_id)
- exam_record(id, user_id, subject_id, score, total, correct_count, duration_sec, detail_json, created_at)
- course(id, title, cover_url, intro, subject_id, access_level, status, sort)
- lesson(id, course_id, title, video_url, duration_sec, sort, access_level)
- live_room(id, title, teacher, cover_url, status[scheduled|live|ended], start_at, play_url, intro) // 播放框架预留
- institution(id, name, city, cover_url, intro, address, phone, status)
- class_type(id, institution_id, name, price_fen, intro, duration_text) // 价格仅展示，报名走留资
- lead(id, user_id, institution_id, class_type_id, name, phone, note, created_at) // 留资
- book(id, title, cover_url, author, price_fen, intro, stock, status)
- banner(id, title, image_url, link_type, link_value, sort, status)
- shortcut(id, title, icon, link_type, link_value, sort, status) // 首页金刚区
- article(id, title, category, content_html, sort, status) // 学习方法/运营文
- product(id, name, type[vip|course|book|question_pack], price_fen, ref_id, status) // 预留，默认不上架
- entitlement(id, user_id, type, starts_at, expires_at) // 预留
- orders(id, user_id, product_id, amount_fen, channel, status, created_at) // 预留，不产生真实订单
- config(key, value) // 远程开关：show_vip_entry/show_order_entry/show_activation 默�� false

## 接口
### 账号
- POST /api/auth/send-code {phone} → 测试期验证码写服务端日志，固定测试码 123456（标注）
- POST /api/auth/login {phone, code} → {token, user}
- GET /api/me → user；PUT /api/me {nickname, province, subject}
### 首页/运营
- GET /api/home → {banners, shortcuts, recommended_courses, articles}
- GET /api/config → {show_vip_entry, show_order_entry, show_activation, app_version}
- GET /api/articles?category= ；GET /api/articles/:id
### 刷题
- GET /api/subjects ；GET /api/subjects/:id/chapters（含每章题量）
- GET /api/questions?subject_id=&chapter_id=&mode=sequential|chapter|special&type=&page=&pageSize=
  专项 mode=special 支持 type/difficulty 过滤；返回题面不含正确答案？一期练习模式带 answer+explanation 本地判分（标注），模考走组卷接口不带答案。
- GET /api/questions/wrong ；GET /api/questions/favorites（需登录，分页）
- POST /api/answers {question_id, chosen, mode} → {correct, answer, explanation}（需登录，自动进错题本）
- POST /api/favorites/:question_id 切换收藏 → {favorited}
- POST /api/exams/paper {subject_id} → {paper_id, questions:[无答案], duration_sec, pass_score}
- POST /api/exams/submit {paper_id, answers:{qid:chosen}, duration_sec} → {score,total,correct_count,passed,detail}
- GET /api/exams/records ；GET /api/exams/ranking?subject_id=（脱敏昵称+分数）
### 课程/直播
- GET /api/courses?subject_id= ；GET /api/courses/:id（含 lessons）
- GET /api/live-rooms ；GET /api/live-rooms/:id
### 机构/图书
- GET /api/institutions?city= ；GET /api/institutions/:id（含 class_types）
- POST /api/leads {institution_id, class_type_id, name, phone, note}（需登录）
- GET /api/books ；GET /api/books/:id（购买预留，无下单接口）
### 付费预留
- GET /api/entitlement/check?resource_type=&resource_id= → 一期恒 {allowed:true, reason:"free_period"}
- GET /api/products → 一期空列表
- GET /api/orders → 一期空列表（需登录）
### 后台管理（/api/admin/*，头 X-Admin-Token，默认 admin123 测试期标注，env 可改）
- CRUD：questions / courses / lessons / institutions / class-types / books / banners / shortcuts / articles / live-rooms
- POST /api/admin/questions/import（CSV 文本 body，格式见 data/题库导入模板.csv）→ {imported, failed, errors}
- GET /api/admin/users ；GET /api/admin/leads ；GET/PUT /api/admin/config
- GET /api/admin/stats → {users, questions, courses, leads, exams}

## 付费预留启用说明（后期）
1. config 打开 show_vip_entry 等开关；2. product 上架定价；3. entitlement/check 改真实判权（查 entitlement 表+access_level）；4. 接支付渠道回调写 orders+entitlement。客户端不改版。

## 未验证标注
- 真机未跑（无 Flutter SDK 本地，CI 出包后 Kevin 真机测）；视频源为公开测试流；直播仅列表+播放框架，无推流/连麦/美颜；验证码测试码；支付未接。
