import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_motion.dart';

class NavBarItem {
  const NavBarItem({required this.icon, required this.selectedIcon, required this.label, this.color = AppColors.blue});

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Color propio de la seccion (pastilla, brillo y etiqueta).
  final Color color;
}

/// Barra de navegacion inferior flotante, con vidrio esmerilado
/// (backdrop blur) y una pastilla en degradado que aparece con resorte
/// detras del icono activo, en vez de la barra solida de Material.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.items, required this.selectedIndex, required this.onSelected});

  final List<NavBarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 950),
      curve: AppMotion.expoOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 46), child: child),
      ),
      child: _bar(context),
    );
  }

  Widget _bar(BuildContext context) {
    // El sistema (barra de gestos o botones) puede ocupar espacio real
    // abajo; sin este margen la barra queda pegada o tapada por el.
    final systemInset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, systemInset > 0 ? systemInset + 8 : 18),
      // Sin BackdropFilter: el blur de fondo se recalculaba en cada cuadro
      // por las animaciones de detras. Un fondo casi opaco con un leve
      // degradado se ve igual sobre la noche Aurora y es gratis.
      child: RepaintBoundary(
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF161B30).withValues(alpha: 0.96),
                const Color(0xFF0E1224).withValues(alpha: 0.97),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 44, offset: const Offset(0, 22)),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < items.length; i++)
                _NavItem(item: items[i], selected: i == selectedIndex, onTap: () => onSelected(i)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({required this.item, required this.selected, required this.onTap});

  final NavBarItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> with SingleTickerProviderStateMixin {
  late final _beat = AnimationController(vsync: this, duration: AppMotion.beat);

  @override
  void initState() {
    super.initState();
    // Late 4 veces al seleccionarse y se queda quieto (antes latia para
    // siempre y forzaba repintar la barra a 60 fps en todas las pantallas).
    if (widget.selected) _beat.repeat(count: 4);
  }

  @override
  void didUpdateWidget(covariant _NavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _beat.repeat(count: 4);
    } else if (!widget.selected && _beat.isAnimating) {
      _beat.stop();
      _beat.value = 1;
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final selected = widget.selected;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: SizedBox(
        width: 60,
        height: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: selected ? 1 : 0),
              duration: const Duration(milliseconds: 600),
              curve: AppMotion.spring,
              builder: (context, t, child) {
                return AnimatedBuilder(
                  animation: _beat,
                  builder: (context, _) {
                    final pulse = selected ? 1 - AppMotion.attack.transform(_beat.value) : 0.0;
                    final a = t.clamp(0.0, 1.0);
                    return SizedBox(
                      width: 46,
                      height: 30,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.scale(
                            scale: (0.35 + 0.65 * t) * (1 + 0.06 * pulse),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color.lerp(item.color, Colors.white, 0.35)!.withValues(alpha: a),
                                    item.color.withValues(alpha: a),
                                  ],
                                ),
                                boxShadow: t > 0.4
                                    ? [
                                        BoxShadow(
                                          color: item.color.withValues(alpha: (0.5 + 0.35 * pulse) * a),
                                          blurRadius: 18 + 10 * pulse,
                                          spreadRadius: -4,
                                          offset: const Offset(0, 8),
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                          ),
                          Icon(
                            selected ? item.selectedIcon : item.icon,
                            size: 21,
                            color: Color.lerp(
                              Color.lerp(AppColors.textTertiary, item.color, 0.45),
                              const Color(0xFF06101A),
                              a,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: Color.lerp(
                  AppColors.textTertiary,
                  Color.lerp(item.color, Colors.white, 0.45),
                  selected ? 1 : 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
