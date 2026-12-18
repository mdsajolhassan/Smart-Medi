import 'package:flutter/material.dart';

/// Owns temporary [ChangeNotifier]s (such as [TextEditingController]s) for the
/// lifetime of a dialog or modal bottom sheet, disposing them only after exit
/// transitions finish and the modal subtree unmounts cleanly.
class ModalControllerScope extends StatefulWidget {
  final List<ChangeNotifier> controllers;
  final WidgetBuilder builder;

  const ModalControllerScope({
    super.key,
    required this.controllers,
    required this.builder,
  });

  @override
  State<ModalControllerScope> createState() => _ModalControllerScopeState();
}

class _ModalControllerScopeState extends State<ModalControllerScope> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
