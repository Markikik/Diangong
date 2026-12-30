# 电工通 App（Flutter Android）

品牌「电工通」自创，配色深蓝 + 琥珀黄，图标为自绘 vector + Flutter 内置 Icons，
无第三方素材/文案/题库。包名 `com.diangong.app`，版本 `0.1.0`。
全部免费服务；VIP/订单/激活为付费预留，由后端 `/api/config` 开关控制显隐（默认隐藏，
代码留入口位），图书购买按钮标注预留。接口以 `../docs/API契约.md` 为准。

## 结构

```
app/
  pubspec.yaml                  依赖：http / video_player / webview_flutter /
                                shared_preferences / share_plus（版本已锁定范围）
  android/                      applicationId com.diangong.app，minSdk 24，
                                label 电工通，INTERNET 权限，允许 http 明文（本地后端）
  lib/
    main.dart                   入口（竖屏、状态初始化、主题）
    theme/app_theme.dart        深蓝+琥珀黄主题
    models/models.dart          契约模型 + 容错解析（options/answer 多格式）
    api/api_client.dart         信封解包、Bearer 鉴权、全部契约接口
    state/app_state.dart        本地持久化（科目/省份、服务器地址、登录、
                                倒计时、直播提醒）+ 远程开关
    widgets/common.dart         路由名 Routes、pushPage、加载/错误/空状态、
                                AsyncView、封面图占位
    widgets/app_icon.dart       全 App 统一渐变立体入口图标（自绘，无图片素材）
    pages/
      splash_page.dart          启动页 + 切换工种（左侧大类收纳/右侧科目网格）
      main_shell.dart           底部 Tab 五个：理论/章节/实操/接线/我的
      theory_page.dart          理论 Tab：工种头、运营横幅、模考引导卡、入口网格
      chapter_page.dart         章节 Tab：章节进度列表 + 专项练习
      practical_tab_page.dart   实操 Tab：实操科目/原理图/元件/计算工具收纳
      listen_page.dart          懒人听题（原生 TTS 朗读题目与解析）
      tips_page.dart            答题技巧（自写技巧文章列表）
      quiz_page.dart            答题页（单选多选判断、即时判分、解析、
                                答题卡跳题、收藏）+ OptionTile/答题卡组件
      question_list_page.dart   错题本 / 收藏夹
      exam_page.dart            模考须知、计时答题、答题卡、交卷成绩、
                                成绩记录、排行榜、分享成绩
      practical_page.dart       实操接线（CustomPainter 自绘原理图 6 类 +
                                元件介绍/步骤/安全要点，自创内容）
      courses_page.dart         课程列表（科目筛选）/详情/目录
      video_page.dart           播放页（video_player、倍速、全屏、分享）
      live_page.dart            直播列表/详情播放框架（推流/连麦预留标注）、
                                开播提醒（本地）
      institutions_page.dart    机构列表（城市筛选）/详情/班型/留资表单
      books_page.dart           图书列表/详情（购买预留标注）
      vip_page.dart             VIP/订单/激活占位（config 开关控制）
      login_page.dart           手机号+验证码（测试码 123456 明示）、ensureLogin
      profile_page.dart         个人中心、资料编辑、设置、服务器地址设置
      articles_page.dart        学习辅助、倒计时工具、文章列表/详情
                                （WebView 本地 HTML 渲染）、H5 容器页
      static_pages.dart         关于 / 隐私政策 / 用户协议（自创文案）
```

## 14 模块对应

1. 启动+选科目/省份：`splash_page.dart`（本地持久化）
2. 理论首页+五 Tab：`theory_page.dart` + `main_shell.dart`（理论/章节/实操/接线/我的）
3. 理论刷题：`chapter_page.dart` + `quiz_page.dart` + `question_list_page.dart` + `listen_page.dart`（听题）+ `tips_page.dart`（技巧）
4. 模拟考试：`exam_page.dart`（须知/计时/答题卡/成绩/记录/排行榜）
5. 实操接线：`practical_page.dart`（原生页，自绘原理图）
6. 视频课程：`courses_page.dart` + `video_page.dart`（倍速/全屏）
7. 直播：`live_page.dart`（列表+播放框架，推流/连麦预留未接入已标注）
8. 机构报名：`institutions_page.dart`（城市筛选/班型/留资）
9. VIP/订单：`vip_page.dart`（config 开关默认隐藏，开时占位标注后期开通）
10. 图书商城：`books_page.dart`（购买预留标注）
11. 登录：`login_page.dart`（测试码提示标注）
12. 个人中心：`profile_page.dart` + `static_pages.dart`
13. H5 混合页：`articles_page.dart` 的 `H5Page` + 文章 WebView 渲染
14. 学习辅助+分享：`articles_page.dart`（文章/倒计时本地实现）+
    share_plus 系统分享（成绩/课程/文章/直播/图书/应用）

未登录可浏览；错题/收藏/成绩/留资/资料编辑需登录时跳登录页（`ensureLogin`）。
练习答题未登录为本地判分，登录后经 `POST /api/answers` 同步记录（自动进错题本）。

## 路由表（Routes 常量 ↔ 页面 ↔ 入口）

跳转统一 `pushPage(context, Routes.x, Page())`，参数经构造函数传递。

| 路由名 | 页面 | 入口 |
|---|---|---|
| /splash | SplashPage | App 启动、清除本地数据后 |
| /select-subject | SelectSubjectPage | 首次启动、理论/章节切换工种、我的 |
| /shell | MainShell | 启动/选科目后 |
| /theory /chapters /practical-tab /wiring /profile | 五个 Tab 页 | 底部导航（理论/章节/实操/接线/我的） |
| /listen /tips | ListenPage/TipsPage | 理论入口网格 |
| /quiz | QuizPage | 顺序/章节/专项、错题/收藏重练 |
| /wrong-book /favorites | QuestionListPage | 理论入口、我的 |
| /exam-intro /exam /exam-result | ExamIntro/Exam/ExamResult | 理论模考引导卡/入口网格 |
| /exam-records /ranking | ExamRecordsPage/RankingPage | 理论入口、我的 |
| /practical /practical-detail | PracticalPage/Detail | 实操 Tab |
| /course-detail /video | CourseDetailPage/VideoPage | 首页推荐、课程 Tab、直播详情 |
| /live /live-detail | LivePage/LiveDetailPage | 首页金刚区 |
| /institution-detail | InstitutionDetailPage | 机构 Tab、首页链接 |
| /books /book-detail | BooksPage/BookDetailPage | 首页金刚区 |
| /vip /orders | VipPage/OrdersPage | config 开关开时：理论入口/我的/VIP 页 |
| /login | LoginPage | 我的、需登录拦截 |
| /edit-profile /settings /server-settings | 资料编辑/设置/服务器地址 | 我的、设置 |
| /about /privacy /agreement | 静态页 | 我的、设置、登录页协议链接 |
| /articles /article-detail /h5 | 文章列表/详情/H5 容器 | 理论实用指南、实操、答题技巧、banner 外链 |
| /countdown | CountdownPage | 理论倒计时卡、实操、我的 |

## 本地运行

前置：Flutter stable（Dart 3.5+）、Android SDK；后端按契约启动（默认端口 8787）。

```bash
cd app
flutter pub get
flutter run            # 默认连测试后端 http://135.126.194.119:8787
```

真机调试：App 内「我的 → 设置 → 服务器地址」改填电脑局域网 IP
（如 `http://192.168.1.10:8787`），保存并测试连接；地址本地持久化。

本地若缺 `android/gradlew`（仓库未提交 wrapper 二进制），先执行一次
`flutter create --platforms=android --project-name diangong_app --org com.diangong .`
只补齐 wrapper 文件，或从任意 Flutter 工程复制 `gradlew*` 与
`gradle/wrapper/gradle-wrapper.jar`；注意不要覆盖现有 `lib/` 与 `pubspec.yaml`
（CI 已自动处理，见下）。

## CI 出包

`.github/workflows/build-android.yml`（仓库根目录）：push 到 main/master
（改动 `app/**`）或手动 `workflow_dispatch` 触发；
setup Java 17 + Flutter stable；用当前 Flutter 脚手架同步 Gradle wrapper 与
AGP/Kotlin 插件版本（避免与新版 Flutter 不兼容）；`flutter pub get` →
`flutter analyze`（info/warning 不阻断）→
`flutter build apk --release --target-platform android-arm64`；
产物重命名为 `Diangong-<版本>-arm64.apk` 上传 artifact（保留 30 天）。
app 在仓库子目录，workflow 已设 `working-directory: app`。

release 包当前用 debug 签名（`android/app/build.gradle.kts`），仅供内部验证；
正式分发前须换自有 release keystore 并妥善保管。

## 未验证项（重要）

- 本机无 Flutter/Dart SDK：**未编译、未运行 flutter analyze、未真机/模拟器验证**。
  仅做了静态自查（import 路径存在、类名引用一致、pubspec 依赖与 import 对应、
  AndroidManifest XML 合法、路由表与入口对应），自查方法与结果见交付回报。
  首次以 CI 出包结果为准，analyze/build 报错需按日志修复。
- 后端接口按契约对接，未与真实后端联调；options/answer/detail 等字段做了多格式
  容错解析，但服务端实际格式仍需联调确认（尤其 chosen 格式、detail 结构、
  difficulty 取值、paper_id 类型）。
- 视频源为后端返回的公开测试流；直播仅列表+播放框架，无推流/连麦/美颜。
- 验证码为测试期固定码 123456；支付未接，VIP/订单/激活/图书购买均为预留。
- 图标为 vector 自绘（深蓝底+琥珀闪电），未做各密度 PNG 与商店素材。
