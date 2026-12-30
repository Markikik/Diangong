import 'package:flutter/material.dart';

/// 全 App 统一入口图标：彩色渐变圆角方块 + 高光层 + 投影 + 白色专属图形，
/// 用 Flutter 容器渐变与内置图标组合自绘，不使用任何第三方图片素材。
/// 每个功能一种配色，风格统一（圆角、尺寸、高光位置一致）。
class AppIcon extends StatelessWidget {
  const AppIcon({
    super.key,
    required this.icon,
    required this.colors,
    this.size = 52,
    this.badge,
  });

  final IconData icon;

  /// 渐变色（左上 → 右下），至少两色。
  final List<Color> colors;
  final double size;

  /// 右上角小角标文字（如 VIP、100、急），无则不显示。
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.30;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.45),
                  blurRadius: size * 0.22,
                  offset: Offset(0, size * 0.10),
                ),
              ],
            ),
            child: Stack(
              children: [
                // 顶部高光，营造立体感
                Positioned(
                  left: size * 0.08,
                  right: size * 0.08,
                  top: size * 0.05,
                  height: size * 0.42,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.38),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(radius),
                    ),
                  ),
                ),
                Center(
                  child: Icon(
                    icon,
                    size: size * 0.52,
                    color: Colors.white,
                    shadows: const [
                      Shadow(
                          color: Colors.black26,
                          blurRadius: 3,
                          offset: Offset(0, 1.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (badge != null && badge!.isNotEmpty)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 功能图标配色表：每个功能专属渐变，全 App 共用，保证风格统一。
abstract final class IconPalette {
  static const vip = [Color(0xFFFFB300), Color(0xFFFF7A00)];
  static const sequential = [Color(0xFF4DA3FF), Color(0xFF1668DC)];
  static const listen = [Color(0xFF7C6CF0), Color(0xFF4A3BC2)];
  static const judge = [Color(0xFF35C4D6), Color(0xFF0E8FA8)];
  static const tips = [Color(0xFF3EC6A7), Color(0xFF0E9B7A)];
  static const chapter = [Color(0xFF5B8DEF), Color(0xFF2B4FC4)];
  static const exam = [Color(0xFF2FBF9B), Color(0xFF0B8A6E)];
  static const records = [Color(0xFF8A7CF0), Color(0xFF5B3ED6)];
  static const wrong = [Color(0xFFFF7A6B), Color(0xFFE63E2E)];
  static const favorite = [Color(0xFFFFC24D), Color(0xFFF08C00)];
  static const highFreq = [Color(0xFFFF8A5C), Color(0xFFE65100)];
  static const custom = [Color(0xFF6C7CF0), Color(0xFF3546C8)];
  static const single = [Color(0xFF4DC3FF), Color(0xFF1478D4)];
  static const multi = [Color(0xFF9B6CF0), Color(0xFF6528C8)];
  static const ranking = [Color(0xFFFFC93D), Color(0xFFF59E00)];
  static const report = [Color(0xFF38B2C4), Color(0xFF0E7C9B)];
  static const guide = [Color(0xFF66BB6A), Color(0xFF2E8B3A)];
  static const countdown = [Color(0xFFFF9E57), Color(0xFFEF6C00)];
  static const wiring = [Color(0xFF3D7BE0), Color(0xFF123E8F)];
  static const practical = [Color(0xFF26A69A), Color(0xFF00695C)];
  static const highVoltage = [Color(0xFFFFB300), Color(0xFFD84315)];
  static const homeCircuit = [Color(0xFF4CAF7D), Color(0xFF1B7A43)];
  static const diagram = [Color(0xFF42A5F5), Color(0xFF1565C0)];
  static const components = [Color(0xFF7E6CF0), Color(0xFF4527A0)];
  static const calculator = [Color(0xFF26C6DA), Color(0xFF00838F)];
  static const motor = [Color(0xFF5C8DEF), Color(0xFF283593)];
  static const help = [Color(0xFF66A6E0), Color(0xFF2B5EA7)];

  // 科目配色
  static const subjectLow = [Color(0xFFFFB300), Color(0xFFFF6D00)];
  static const subjectHigh = [Color(0xFFFF7043), Color(0xFFD84315)];
  static const subjectWeld = [Color(0xFF8D9BB5), Color(0xFF37474F)];
  static const subjectCable = [Color(0xFF4DA3FF), Color(0xFF0D47A1)];
  static const subjectRelay = [Color(0xFF7C6CF0), Color(0xFF311B92)];
  static const subjectTest = [Color(0xFF26C6DA), Color(0xFF006064)];
  static const subjectHeight = [Color(0xFF66BB6A), Color(0xFF1B5E20)];
  static const subjectFridge = [Color(0xFF4DD0E1), Color(0xFF0277BD)];
  static const subjectDefault = [Color(0xFF5B8DEF), Color(0xFF1A3A7A)];
}
