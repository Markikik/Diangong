import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import 'articles_page.dart';
import 'learn_page.dart';
import 'practical_page.dart';
import 'simulation/simulation_home_page.dart';

/// 实操 Tab：实操科目/任务总览（低压任务、高压自学、原理图、元件、计算工具）。
/// 接线仿真在「接线」Tab，这里是科目与学习资料收纳，入口不重复迷路：
/// 低压实操任务卡直达仿真任务列表（与接线 Tab 同一真实功能）。
class PracticalTabPage extends StatelessWidget {
  const PracticalTabPage({super.key, this.onOpenWiring});

  /// 切到接线 Tab（低压实操任务入口优先切 Tab，不叠一层页面）。
  final VoidCallback? onOpenWiring;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('实操')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                if (onOpenWiring != null) {
                  onOpenWiring!();
                } else {
                  pushPage(
                      context, Routes.simulation, const SimulationHomePage());
                }
              },
              child: const Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    AppIcon(
                        icon: Icons.precision_manufacturing,
                        colors: IconPalette.wiring,
                        size: 60),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('低压实操 · 仿真接线',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800)),
                          SizedBox(height: 5),
                          Text(
                            '6 个任务带判分 + 自由创作：接线、通电、短路跳闸真实模拟（低压电工为主）',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
          const SectionHeader(title: '实操科目'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 132,
              children: [
                _card(
                  context,
                  icon: Icons.bolt,
                  colors: IconPalette.highVoltage,
                  title: '高压实操',
                  subtitle: '倒闸操作 · 安全用具 · 验电接地',
                  onTap: () => pushPage(
                      context, Routes.highVoltage, const HighVoltagePage()),
                ),
                _card(
                  context,
                  icon: Icons.home,
                  colors: IconPalette.homeCircuit,
                  title: '家用电路',
                  subtitle: '照明、插座、漏保接线原理',
                  onTap: () => pushPage(
                      context, Routes.practical, const PracticalPage()),
                ),
                _card(
                  context,
                  icon: Icons.account_tree,
                  colors: IconPalette.diagram,
                  title: '原理图',
                  subtitle: '${practicalTopics.length} 张接线原理图与步骤',
                  onTap: () => pushPage(
                      context, Routes.practical, const PracticalPage()),
                ),
                _card(
                  context,
                  icon: Icons.memory,
                  colors: IconPalette.components,
                  title: '元件宝典',
                  subtitle: '常用元件用途与选型要点',
                  onTap: () => pushPage(
                      context, Routes.components, const ComponentsPage()),
                ),
              ],
            ),
          ),
          const SectionHeader(title: '计算工具'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.calculate,
                    colors: IconPalette.calculator,
                    title: '电工计算',
                    subtitle: '欧姆定律 · 功率 · 线径估算',
                    onTap: () => pushPage(
                        context, Routes.calculator, const CalculatorPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.settings,
                    colors: IconPalette.motor,
                    title: '电机计算',
                    subtitle: '额定电流 · 转速估算',
                    onTap: () => pushPage(context, Routes.calculator,
                        const CalculatorPage(initialSection: 'motor')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.lightbulb,
                    colors: IconPalette.guide,
                    title: '实用指南',
                    subtitle: '备考规划与刷题方法文章',
                    onTap: () => pushPage(
                        context, Routes.articles, const ArticlesPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _card(
                    context,
                    icon: Icons.timer,
                    colors: IconPalette.countdown,
                    title: '考试倒计时',
                    subtitle: '设置考试日期安排节奏',
                    onTap: () => pushPage(
                        context, Routes.countdown, const CountdownPage()),
                  ),
                ),
              ],
            ),
          ),
          const CountdownCard(),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required List<Color> colors,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(icon: icon, colors: colors, size: 48),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4)),
            ],
          ),
        ),
      ),
    );
  }
}
