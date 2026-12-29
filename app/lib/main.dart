import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pages/splash_page.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await appState.init();
  runApp(const DiangongApp());
}

class DiangongApp extends StatelessWidget {
  const DiangongApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '电工通',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // 页面跳转统一走 pushPage + RouteSettings(name)（路由名见 widgets/common.dart Routes），
      // 参数经构造函数传递，故不注册 named routes 表。
      home: const SplashPage(),
      builder: (context, child) {
        // 限制系统字号放大上限，避免大字号下布局溢出
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

// 路由名常量集中定义于 widgets/common.dart 的 Routes，此处 re-export 便于查阅。
typedef AppRoutes = Routes;
