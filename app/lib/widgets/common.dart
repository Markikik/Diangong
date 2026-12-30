import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

/// 路由名常量（入口与页面一一对应，见 app/README.md 路由表）。
abstract final class Routes {
  static const splash = '/splash';
  static const selectSubject = '/select-subject';
  static const shell = '/shell';
  static const home = '/home';
  static const practice = '/practice';
  static const quiz = '/quiz';
  static const wrongBook = '/wrong-book';
  static const favorites = '/favorites';
  static const examIntro = '/exam-intro';
  static const exam = '/exam';
  static const examResult = '/exam-result';
  static const examRecords = '/exam-records';
  static const ranking = '/ranking';
  static const practical = '/practical';
  static const practicalDetail = '/practical-detail';
  static const courses = '/courses';
  static const courseDetail = '/course-detail';
  static const video = '/video';
  static const live = '/live';
  static const liveDetail = '/live-detail';
  static const institutions = '/institutions';
  static const institutionDetail = '/institution-detail';
  static const books = '/books';
  static const bookDetail = '/book-detail';
  static const vip = '/vip';
  static const orders = '/orders';
  static const login = '/login';
  static const profile = '/profile';
  static const editProfile = '/edit-profile';
  static const settings = '/settings';
  static const serverSettings = '/server-settings';
  static const about = '/about';
  static const privacy = '/privacy';
  static const agreement = '/agreement';
  static const articles = '/articles';
  static const articleDetail = '/article-detail';
  static const h5 = '/h5';
  static const tools = '/tools';
  static const countdown = '/countdown';
  static const learn = '/learn';
  static const report = '/report';
  static const calculator = '/calculator';
  static const components = '/components';
  static const faq = '/faq';
  static const simulation = '/simulation';
  static const highVoltage = '/high-voltage';
  static const theory = '/theory';
  static const chapters = '/chapters';
  static const practicalTab = '/practical-tab';
  static const wiring = '/wiring';
  static const listen = '/listen';
  static const tips = '/tips';
}

Future<T?> pushPage<T>(BuildContext context, String routeName, Widget page) {
  return Navigator.of(context).push<T>(
    MaterialPageRoute<T>(
      settings: RouteSettings(name: routeName),
      builder: (_) => page,
    ),
  );
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String errorMessage(Object error) {
  if (error is ApiException) return error.message;
  return '加载失败，请稍后重试';
}

/// 服务器地址设置弹窗：任何全屏错误态都能直接改地址，保存后回调重试，
/// 避免首次启动/换服务器时卡死在无出口的错误页。返回 true 表示已保存。
Future<bool> showServerSettingsDialog(BuildContext context) async {
  final controller = TextEditingController(text: appState.baseUrl);
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('服务器设置'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'API Base URL',
              hintText: AppState.defaultBaseUrl,
              prefixIcon: Icon(Icons.dns_outlined),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            '保存后将用新地址自动重试加载。',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          TextButton(
            onPressed: () => controller.text = AppState.defaultBaseUrl,
            child: const Text('恢复默认地址'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () async {
            final url = controller.text.trim().replaceAll(RegExp(r'/+$'), '');
            final uri = Uri.tryParse(url);
            final valid = uri != null &&
                (uri.scheme == 'http' || uri.scheme == 'https') &&
                uri.host.isNotEmpty;
            if (!valid) {
              showSnack(dialogContext, '请输入合法地址，如 ${AppState.defaultBaseUrl}');
              return;
            }
            await appState.setBaseUrl(url);
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop(true);
            }
          },
          child: const Text('保存并重试'),
        ),
      ],
    ),
  );
  controller.dispose();
  return saved ?? false;
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = '加载中…'});
  final String message;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.navy),
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                size: 52, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final saved = await showServerSettingsDialog(context);
                if (saved) onRetry();
              },
              icon: const Icon(Icons.dns_outlined),
              label: const Text('服务器设置'),
            ),
            const SizedBox(height: 8),
            Text('当前服务器：${appState.baseUrl}',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.showServerSettings = false,
  });
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 空数据可能源于服务器地址错误时（如选科目页），给出改地址出口。
  final bool showServerSettings;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
            if (showServerSettings) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () async {
                  final saved = await showServerSettingsDialog(context);
                  if (saved) onAction?.call();
                },
                icon: const Icon(Icons.dns_outlined),
                label: const Text('服务器设置'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// FutureBuilder 统一封装：加载 / 错误重试 / 空状态。
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.future,
    required this.onRetry,
    required this.builder,
    this.isEmpty,
    this.emptyMessage = '暂无数据',
    this.emptyIcon = Icons.inbox_outlined,
  });
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;
  final bool Function(T data)? isEmpty;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (snapshot.hasError) {
          return ErrorView(
            message: errorMessage(snapshot.error!),
            onRetry: onRetry,
          );
        }
        final data = snapshot.data as T;
        if (isEmpty != null && isEmpty!(data)) {
          return EmptyView(
            message: emptyMessage,
            icon: emptyIcon,
            actionLabel: '刷新',
            onAction: onRetry,
            showServerSettings: true,
          );
        }
        return builder(data);
      },
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.showServerSettings = false,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 空数据可能源于服务器地址错误时（如选科目页），给出改地址出口。
  final bool showServerSettings;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: AppColors.amber,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const Spacer(),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// 网络封面图：空地址或加载失败时显示自创渐变占位（图标为 Flutter 内置 Icons）。
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.icon = Icons.school_outlined,
    this.borderRadius = 10,
  });
  final String url;
  final double? width;
  final double? height;
  final IconData icon;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(icon, color: AppColors.amber, size: 34),
    );
    if (url.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : placeholder,
      ),
    );
  }
}

class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.label, this.color = AppColors.navy});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
