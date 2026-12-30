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

电工通是一款面向电工考试学员的免费学习工具，提供理论刷题、模拟考试、实操接线示意、电工计算与学习方法文章等服务。

本期全部功能免费开放。VIP、订单与激活等付费入口仅为后期预留，默认隐藏，不产生任何真实订单与收费。

实操接线图为学习示意，不能替代持证电工的现场作业规范。实际接线作业须由持证人员按规程断电、验电后操作。

如发现题目有误，可在答题页点「题目纠错」提交，我们会核查处理；常见问题见「我的 - 帮助与反馈」。
''';

const privacyBody = '''
隐私政策（电工通 v0.1.0）

1. 收集的信息
为提供答题记录、错题本、收藏、考试成绩与题目纠错服务，我们会收集你的手机号（登录账号）、昵称、所选科目与省份，以及你主动提交的纠错内容。

2. 信息用途
上述信息仅用于账号登录、学习记录同步、成绩排行（昵称脱敏展示）与纠错处理，不会出售给第三方。

3. 本地存储
科目/省份选择、服务器地址、考试倒计时、刷题进度保存在你的设备本地；清除本地数据可在「设置」中完成。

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
电工通提供电工考试相关的刷题、模拟考试、实操接线示意、电工计算与学习文章等免费服务。题目与解析仅供学习参考，不保证与正式考试完全一致。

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

/// 帮助与反馈：自写常见问题（无假客服入口；题目问题走答题页纠错）。
class FaqPage extends StatelessWidget {
  const FaqPage({super.key});

  static const _faqs = <(String, String)>[
    ('登录验证码是多少？', '测试期间验证码为固定测试码 123456，登录页有明示标注；正式上线后将切换为短信验证码。'),
    (
      '错题和收藏会同步吗？',
      '登录后答题记录会同步到账号：答错的题自动进入错题本，收藏的题进入收藏夹，换设备登录同一账号即可查看。未登录时为本地练习，不同步。'
    ),
    ('刷题刷到一半退出，下次能继续吗？', '顺序刷题与章节刷题会在本机保存进度，再次进入时会提示继续上次进度或重新开始。'),
    (
      '模拟考试是什么口径？',
      '组卷 100 题（判断约 40、单选约 60，题库不足时按现有题量组卷并明示），满分 100 分、80 分及格，限时作答、交卷判分，答错的题自动进入错题本。'
    ),
    (
      '题目答案或解析有问题怎么办？',
      '在答题页点右上角「题目纠错」图标（或解析下方「题目有误？点此纠错」），填写问题描述提交即可，需先登录。我们会核查处理。'
    ),
    ('如何重置做题记录？', '在「我的 - 重置做题记录」操作，会清除答题、错题与模考记录并保留收藏，操作前有二次确认，重置后不可恢复。'),
    ('页面加载失败怎么办？', '先检查网络；仍失败可在错误页或「我的 - 设置 - 服务器地址」中确认服务器地址是否正确，也可恢复默认地址后重试。'),
    ('实操接线图能照着施工吗？', '接线图为学习原理示意，不能替代现场作业规范。实际接线须由持证人员按规程断电、验电后操作。'),
    (
      '特种作业证还要定期复审吗？',
      '新规已取消定期复审，改为 6 年一换证：有效期内不单独复审，到期前 6 个月参加理论培训并通过理论考试即可换证，不考实操。'
    ),
    (
      '高压电工证能干低压活吗？',
      '可以。高压电工证可直接从事低压作业，无需再考低压电工证；反之低压证不能从事高压作业。'
    ),
    (
      '电工、焊工还要另外考高处作业证吗？',
      '在本职作业范围内不再重复考取高处作业证；超出本职范围的高处作业仍按规定取证。'
    ),
    (
      '异地能报考、换证吗？',
      '可以。特种作业证跨省通办，已取消户籍和从业地限制；应用内选择备考城市仅用于学习偏好，不限制报考地。'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('帮助与反馈')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('常见问题解答；题目有误请在答题页使用「题目纠错」提交。',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          for (final faq in _faqs)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: ExpansionTile(
                leading: const Icon(Icons.help_outline, color: AppColors.navy),
                title: Text(faq.$1,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(faq.$2, style: const TextStyle(height: 1.6))],
              ),
            ),
        ],
      ),
    );
  }
}
