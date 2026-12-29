# 电工通（暂定名）— 电工考试学习 App 全量复刻

参照同类产品功能结构自研：14 模块全覆盖，品牌/配色/图标/文案自创，题库自写（110 道样题），不调用任何第三方业务接口。
一期全部免费；付费仅预留（见下），不接真实支付。不上架、测试用，按可交付质量做。

## 架构
- `app/` Flutter Android（包名 com.diangong.app，版本 0.1.0，24 个 Dart 文件约 7957 行）
- `server/` Node 24 零依赖后端（内置 http + node:sqlite），端口 8787
- `admin/` 后台管理 Web（原生无构建，后端静态托管 /admin）
- `data/` 样题 seed（110 道：低压 65/高压 28/焊工 17）+ CSV 导入模板 + 导入说明
- `docs/API契约.md` 接口契约（模型/接口/付费预留/未验证标注）
- `.github/workflows/build-android.yml` CI 出 arm64 APK

## 本地启动
```bash
node server/index.js          # 后端+后台 http://localhost:8787/admin
# 后台 token 默认 admin123（测试期，env ADMIN_TOKEN 改）；登录验证码测试码 123456
```
App：设置页填 API 地址（模拟器默认 http://10.0.2.2:8787，真机填电脑局域网 IP:8787）。

## CI 出包
仓库未建（待 Kevin 拍板新建/公开）。建仓后把本目录推上 GitHub，Actions 自动或手动触发 build-android，产物 Diangong-0.1.0-arm64.apk。release 暂 debug 签名，正式分发前换自有 keystore。

## 14 模块
启动选科目/省份、首页（banner/金刚区/推荐/文章）、理论刷题（顺序/章节/专项/答题卡/错题/收藏）、模拟考试（计时/成绩/记录/排行）、实操接线（自绘原理图+元件/安全）、视频课程（列表/详情/播放倍速）、直播（列表+播放框架，推流/连麦/美颜预留明示）、机构报名（筛选/详情/班型/留资）、VIP/订单/激活（config 开关默认隐藏）、图书商城（购买预留）、登录、个人中心、H5 容器、学习辅助（文章+倒计时）+系统分享。

## 付费预留启用（后期）
数据表 product/entitlement/orders 已建，内容表 access_level 一期全 free；权益校验接口一期恒放行；入口由 /api/config 开关控制默认隐藏。启用：后台打开开关 → product 上架定价 → entitlement/check 改真实判权 → 接支付回调写 orders+entitlement。客户端不改版。

## 验证状态
- 后端：真跑冒烟全过（登录/刷题/错题/收藏/模考/留资/后台 CRUD/CSV 导入/开关），协调者复跑 health/config/questions/admin 均正常，seed 116 题（110 样题+6 内置）。
- 后台 Web：静态托管 200、JS 语法与所调 API 冒烟过；未在真实浏览器点过。
- App：静态自查过（import/类名/路由 39 条/AndroidManifest/YAML/无空 handler）；**未编译、未 flutter analyze、未真机/模拟器验证**（本机无 Flutter SDK），首次以 CI 出包为准。
- 视频为公开测试流；直播无推流/连麦/美颜；验证码测试码；支付未接；图标无各密度 PNG。

## 待 Kevin 确认
1. GitHub 建仓（新建仓库名/公开或私有）后才能 CI 出 APK；或本地装 Flutter 出包。
2. 品牌名「电工通」与包名 com.diangong.app 是否保留。
3. 后端部署位置（本机测试/云服务器）；真机测试时 App 填对应地址。
4. 题库扩充：后台 CSV 批量导入（模板在 data/），Kevin 后续加自己的题。
