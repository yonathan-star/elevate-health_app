import 'package:flutter/material.dart';

class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? centerAction; // optional center FAB action
  final VoidCallback? centerLongPress; // optional long-press for center action
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.centerAction,
    this.centerLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Padding(
      // slightly raise the nav bar by reducing bottom padding and increasing
      // the container height so it sits a bit higher above the screen edge.
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8),
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(36),
          boxShadow: [
            BoxShadow(
              color: const Color.fromRGBO(0, 0, 0, 0.06),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(
              Icons.home_rounded,
              'Tracker',
              0,
              currentIndex == 0,
              onTap,
              primary,
            ),
            _navItem(
              Icons.group_rounded,
              'Friends',
              1,
              currentIndex == 1,
              onTap,
              primary,
            ),
            // center FAB space — show a tappable camera icon when centerAction
            // is supplied.
            GestureDetector(
              onTap: centerAction,
              onLongPress: centerLongPress,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.camera_alt_rounded, color: Colors.white),
              ),
            ),
            _navItem(
              Icons.emoji_events_rounded,
              'Progress',
              2,
              currentIndex == 2,
              onTap,
              primary,
            ),
            _navItem(
              Icons.person_outline,
              'Profile',
              3,
              currentIndex == 3,
              onTap,
              primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label,
    int idx,
    bool active,
    ValueChanged<int> onTap,
    Color primary, {
    bool showLabel = true,
  }) {
    return GestureDetector(
      onTap: () => onTap(idx),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: active
                  ? primary.withAlpha((0.12 * 255).toInt())
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: active ? primary : Colors.grey[500]),
          ),
          if (showLabel) const SizedBox(height: 4),
          if (showLabel)
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: active ? primary : Colors.grey[600],
              ),
            ),
        ],
      ),
    );
  }
}
