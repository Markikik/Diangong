import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_page.dart';

/// VIP / 订单 / 激活：付费预留。
/// 入口由 /api/config 开关控制（默认隐藏）；开关打开时显示本占位页并标注后期开通。
class VipPage extends StatefulWidget {
  const VipPage({super.key});

  @override
  State<VipPage> createState() => _VipPageState();
}

class _VipPageState extends State<VipPage> {
  late Future<List<Product>> _future;
  final _codeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _future = appState.api.products();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _future = appState.api.products());

  void _reservedDialog(String feature) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$feature预留'),
        content: const Text('付费功能为后期预留，本期全部免费，尚未开通支付，不会产生订单或收费。'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('VIP 会员')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.navyLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.workspace_premium_outlined,
                        color: AppColors.amber, size: 32),
                    SizedBox(width: 10),
                    Text('电工通 VIP',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
                SizedBox(height: 12),
                Text(
                  '本期全部功能免费开放。VIP 为后期预留，正式开通前不会收费。',
                  style: TextStyle(color: Colors.white70, height: 1.6),
                ),
              ],
            ),
          ),
          const SectionHeader(title: '会员产品（预留）'),
          SizedBox(
            height: 180,
            child: AsyncView<List<Product>>(
              future: _future,
              onRetry: _retry,
              isEmpty: (list) => list.isEmpty,
              emptyMessage: '暂无上架产品，后期开通后将在这里展示',
              emptyIcon: Icons.workspace_premium_outlined,
              builder: (products) => ListView.separated(
                itemCount: products.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final p = products[i];
                  return Card(
                    child: ListTile(
                      title: Text(p.name),
                      subtitle: Text(p.type),
                      trailing: Text(fenToYuan(p.priceFen),
                          style: const TextStyle(
                              color: AppColors.amberDark,
                              fontWeight: FontWeight.w700)),
                      onTap: () => _reservedDialog('购买'),
                    ),
                  );
                },
              ),
            ),
          ),
          if (appState.config.showActivation) ...[
            const SectionHeader(title: '激活码（预留）'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _codeController,
                      decoration: const InputDecoration(
                        labelText: '激活码',
                        prefixIcon: Icon(Icons.key_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: () {
                        if (_codeController.text.trim().isEmpty) {
                          showSnack(context, '请输入激活码');
                          return;
                        }
                        _reservedDialog('激活');
                      },
                      child: const Text('激活（预留）'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (appState.config.showOrderEntry) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('我的订单'),
              onPressed: () async {
                if (await ensureLogin(context) && context.mounted) {
                  pushPage(context, Routes.orders, const OrdersPage());
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// 订单列表（预留：一期空列表）。
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = appState.api.orders();
  }

  void _retry() => setState(() => _future = appState.api.orders());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的订单')),
      body: AsyncView<List<Map<String, dynamic>>>(
        future: _future,
        onRetry: _retry,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: '暂无订单（付费为后期预留，本期不产生订单）',
        emptyIcon: Icons.receipt_long_outlined,
        builder: (orders) => ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: orders.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final o = orders[i];
            return Card(
              child: ListTile(
                title: Text('订单 #${asInt(o['id'])}'),
                subtitle: Text(
                  '${formatDateTime(asStr(o['created_at']))} · ${asStr(o['status'])}',
                ),
                trailing: Text(fenToYuan(asInt(o['amount_fen']))),
              ),
            );
          },
        ),
      ),
    );
  }
}
