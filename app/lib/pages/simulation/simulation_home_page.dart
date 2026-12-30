/// 电工通实操仿真 —— 入口页（学习专区用）：任务列表 + 自由创作。
///
/// 低压仿真：接线 → 通电 → 引擎真实求解（灯亮/电机转/短路跳闸/自锁保持）。
/// 高压实操不做仿真，由自学内容覆盖。
library;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'sim_tasks.dart';
import 'simulation_page.dart';

/// 仿真入口页。
class SimulationHomePage extends StatelessWidget {
  const SimulationHomePage({super.key, this.embedded = false});

  /// 接线 Tab 内嵌时不显示返回式顶栏，标题改为「接线」。
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(embedded ? '接线' : '实操仿真')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.electric_bolt, color: AppColors.amber),
                    SizedBox(width: 8),
                    Text('低压接线仿真',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  '亲手接线、通电求解：灯会亮、电机能转、短路会跳闸、自锁能保持。'
                  '点两个端子连线，点导线删除，点开关拨动，按住按钮启动。',
                  style: TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber_outlined,
                    size: 18, color: AppColors.amberDark),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '仿真仅供学习原理，不能替代现场作业规范。实际接线须由持证人员按规程断电、验电后操作。',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader(title: '任务模式（带判分）'),
          for (var i = 0; i < simTasks.length; i++)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.navy,
                  foregroundColor: AppColors.amber,
                  child: Text('${i + 1}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                title: Text(simTasks[i].title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(simTasks[i].summary),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => pushPage(
                  context,
                  SimulationRoutes.task,
                  SimulationPlayPage(task: simTasks[i]),
                ),
              ),
            ),
          const SectionHeader(title: '自由创作'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: ListTile(
              leading:
                  const Icon(Icons.handyman_outlined, color: AppColors.navy),
              title: const Text('自由接线实验室',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('自选元件添加、拖动布局、接线通电，验证自己的想法'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => pushPage(
                context,
                SimulationRoutes.free,
                const SimulationPlayPage(task: null),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
