import 'package:flutter/material.dart';
import '../../core/security/screen_guard.dart';

/// Activates Android FLAG_SECURE while this screen/widget is visible.
class SecureScreenWrapper extends StatefulWidget {
  const SecureScreenWrapper({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  State<SecureScreenWrapper> createState() => _SecureScreenWrapperState();
}

class _SecureScreenWrapperState extends State<SecureScreenWrapper> {
  @override
  void initState() {
    super.initState();
    ScreenGuard.setSecure(true);
  }

  @override
  void dispose() {
    ScreenGuard.setSecure(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
