/// 电工通实操仿真模块出口。
///
/// 父级/前端接入口只需：
/// ```dart
/// import 'pages/simulation/simulation.dart';
/// pushPage(context, SimulationRoutes.home, const SimulationHomePage());
/// ```
/// 任务列表为 [simTasks]，引擎/模型为纯 Dart（可独立自测，见 sim_selftest.dart）。
library;

export 'sim_engine.dart';
export 'sim_model.dart';
export 'sim_tasks.dart';
export 'simulation_home_page.dart';
export 'simulation_page.dart';
