import 'package:flutter/material.dart';

class CameraFab extends StatelessWidget {
  final VoidCallback onPressed;
  final VoidCallback? onLongPress;
  const CameraFab({super.key, required this.onPressed, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    // Wrap FAB so we can detect long-press for barcode scanning.
    return GestureDetector(
      onLongPress: onLongPress,
      child: FloatingActionButton(
        onPressed: onPressed,
        backgroundColor: Theme.of(context).colorScheme.primary,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(
          Icons.camera_alt_rounded,
          size: 32,
          color: Colors.white,
        ),
      ),
    );
  }
}
