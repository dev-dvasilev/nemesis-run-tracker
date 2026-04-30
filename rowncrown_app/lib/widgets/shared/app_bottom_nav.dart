import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int>? onTabSelected;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _BottomNavItem(icon: Icons.home_outlined,         label: 'Home',   selected: currentIndex == 0, onTap: () => onTabSelected?.call(0)),
          _BottomNavItem(icon: Icons.people_outlined,       label: 'Feed',   selected: currentIndex == 1, onTap: () => onTabSelected?.call(1)),
          _BottomNavItem(icon: Icons.show_chart,            label: 'Runs',   selected: currentIndex == 2, onTap: () => onTabSelected?.call(2)),
          _BottomNavItem(icon: Icons.emoji_events_outlined, label: 'Crowns', selected: currentIndex == 3, onTap: () => onTabSelected?.call(3)),
          _BottomNavItem(icon: Icons.person_outline,        label: 'Profile',selected: currentIndex == 4, onTap: () => onTabSelected?.call(4)),
        ],
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : Colors.white60;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: color, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
