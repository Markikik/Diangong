import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 关于 / 隐私政策 / 用户协议（自创文案）。
class StaticTextPage extends StatelessWidget {
  const StaticTextPage({super.key, required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(
          body,
          style: const TextStyle(
            fontSize: 14,
            height: 1.7,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

const aboutBody = '''
电工通 v0.1.0

电工通是一款面向电工考试学员的免费学习工具，提供理论刷题、模拟考试、实操接线示意、视频课程、直播预告、机构报名咨询与学习方法文章等服务。

本期全部功能免费开放。VIP、订单与激活等付费入口仅为后期预留，默认隐藏，不产生任何真实订单与收费。

实操接线图为学习示意，不能替代持证电工的现场作业规范。实际接线作业须由持证人员按规程断电、验电后操作。

如对题目或课程内容有疑问，可通过机构详情页的联系方式咨询，或在后续版本中通过意见反馈入口提交。
''';

const privacyBody = '''
隐私政策（电工通 v0.1.0）

1. 收集的信息
为提供答题记录、错题本、收藏、考试成绩与机构报名留资服务，我们会收集你的手机号（登录账号）、昵称、所选科目与省份，以及你主动提交的报名姓名、手机号与备注。

2. 信息用途
上述信息仅用于账号登录、学习记录同步、成绩排行（昵称脱敏展示）与机构回访联系，不会出售给第三方。

3. 本地存储
科目/省份选择、服务器地址、考试倒计时、直播提醒保存在你的设备本地；清除本地数据可在「设置」中完成。

4. 权限说明
应用仅申请网络权限，用于访问学习服务接口；不申请定位、通讯录、相机等权限。

5. 你的权利
你可随时退出登录、修改个人资料或清除本地数据。如需注销账号与删除服务端数据，请联系运营方处理。

6. 未成年人
本应用面向备考学员，如你是未成年人，请在监护人指导下使用。

本政策如有更新，将在应用内公示。
''';

const agreementBody = '''
用户协议（电工通 v0.1.0）

1. 服务内容
电工通提供电工考试相关的刷题、模拟考试、课程、直播预告、机构信息与学习文章等免费服务。题目与解析仅供学习参考，不保证与正式考试完全一致。

2. 账号使用
你应使用本人手机号登录，并对账号下的操作负责。测试期间验证码为固定测试码，正式上线后将切换为短信验证码。

3. 行为规范
不得利用本应用从事违法违规活动，不得恶意刷取接口、干扰服务正常运行。

4. 付费预留
本期不提供付费购买。后期如开通 VIP 等付费服务，将另行公示价格与规则，并以你主动确认的订单为准。

5. 免责声明
实操内容为原理示意，实际作业须遵守电力安全规程并由持证人员操作。因违规操作造成的后果由操作者自行承担。

6. 协议变更
协议如有变更，将在应用内公示；继续使用即视为接受变更后的协议。
''';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) =>
      const StaticTextPage(title: '关于电工通', body: aboutBody);
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) =>
      const StaticTextPage(title: '隐私政策', body: privacyBody);
}

class AgreementPage extends StatelessWidget {
  const AgreementPage({super.key});
  @override
  Widget build(BuildContext context) =>
      const StaticTextPage(title: '用户协议', body: agreementBody);
}
