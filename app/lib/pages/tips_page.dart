import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'articles_page.dart';

/// 答题技巧：自写技巧文章列表（本地内容，离线可看）+ 服务器考试技巧文章入口。
/// 内容为通用备考方法，不承诺通过率、不引用竞品文案。
class TipsPage extends StatelessWidget {
  const TipsPage({super.key});

  static const _tips = <(String, String, List<String>)>[
    (
      '判断题：盯住绝对化表述',
      '判断题最常见的坑在「必须、严禁、全部、只能、一定」等绝对词。',
      [
        '安全规程类题目中，「严禁带电作业」「必须验电接地」这类绝对表述往往是对的，因为规程本身就是硬性要求。',
        '涉及数值范围、适用条件时出现「全部、任何、都」要警惕，很多错题把「一般情况下」偷换成「所有情况」。',
        '拿不准时回想条文原意：这条规定有没有例外情形？有例外却说「一律」，多半是错的。',
      ],
    ),
    (
      '多选题：宁缺毋滥，逐项判断',
      '多选少选、错选都不得分（以当地考试规则为准），逐项过比凭感觉选更稳。',
      [
        '把每个选项当成一道判断题独立判断对错，不要被选项之间的包含关系带偏。',
        '先排除明显错误的选项，再在剩余项里确认：与题干无关的「正确废话」也不要选。',
        '四个选项全选的概率并不高，遇到全选冲动时重点复查最弱的那一项。',
      ],
    ),
    (
      '数值题：先记关键数，再看单位',
      '安全距离、绝缘电阻、动作电流等数值是高频考点。',
      [
        '把常考数值做成一页纸：如漏保 30mA、接地线截面不小于 25mm²、10kV 安全距离 0.70m 等，考前反复看。',
        '看清题干单位是 kV 还是 V、mA 还是 A，单位换算错误是数值题最常见的丢分点。',
        '选项数值接近时，回忆条文的适用电压等级或场所，别把高压数值套到低压题上。',
      ],
    ),
    (
      '模考节奏：先易后难，留检查时间',
      '100 题先保证会做的全对，再攻难题。',
      [
        '第一遍快速作答，卡住超过半分钟的题先标记跳过，不要在一道题上耗掉三道题的时间。',
        '判断题快速过，单选题稳扎稳打，多选题留到第二遍逐项判断。',
        '最后留 10 分钟检查标记题和答题卡，确认没有漏答、错位。',
        '连续几次模考稳定在 80 分以上再上考场；只刷题不模考，时间分配容易翻车。',
      ],
    ),
    (
      '错题复盘：错因分类比刷量重要',
      '错题本不是收藏夹，要按错因处理。',
      [
        '把错题分成三类：知识点不会、审题看错、数值记混。知识点不会的回章节重刷，审题错的练圈关键词，数值混的做对比表。',
        '隔天重做错题，能连续做对两次再放过；当天看懂不等于记住。',
        '同一知识点反复错，说明概念没通，配合实操接线或原理图理解，比硬背答案有效。',
      ],
    ),
    (
      '实操题：顺序就是安全',
      '实操考核看步骤顺序，顺序错了轻则扣分重则判定不合格。',
      [
        '停电操作记顺序：先断断路器，再拉负荷侧隔离开关，最后拉电源侧；送电相反。',
        '验电在挂接地线之前，挂接地线先接接地端后接导体端，拆时相反。',
        '接线类先断电验电再动手，开关控制火线、漏保零线不重复接地等原则题与实操互相印证。',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('答题技巧')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('自写备考技巧，配合刷题和模考一起用。技巧只能帮你少丢冤枉分，知识点本身还得刷扎实。',
                style: TextStyle(color: AppColors.textSecondary, height: 1.5)),
          ),
          for (final tip in _tips)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ExpansionTile(
                leading:
                    const Icon(Icons.lightbulb_outline, color: AppColors.navy),
                title: Text(tip.$1,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(tip.$2),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in tip.$3)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ',
                              style: TextStyle(
                                  color: AppColors.amberDark,
                                  fontWeight: FontWeight.w800)),
                          Expanded(
                            child:
                                Text(line, style: const TextStyle(height: 1.6)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const SectionHeader(title: '更多文章'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: ListTile(
              leading:
                  const Icon(Icons.article_outlined, color: AppColors.navy),
              title: const Text('考试技巧与学习方法文章'),
              subtitle: const Text('服务器文章库，持续更新'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => pushPage(
                context,
                Routes.articles,
                const ArticlesPage(initialCategory: '考试技巧'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
