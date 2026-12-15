import 'package:flutter/material.dart';

/// Owns a [TextEditingController] for a dialog.
///
/// `showDialog` returns as soon as the dialog is popped, but its closing
/// animation is still running and the TextField is still on screen. Disposing
/// the controller at that moment crashes the app, so the controller lives in
/// this State and is disposed only when the dialog is really removed.
class TextControllerScope extends StatefulWidget {
  const TextControllerScope({super.key, this.initialText = '', required this.builder});

  final String initialText;
  final Widget Function(BuildContext context, TextEditingController controller) builder;

  @override
  State<TextControllerScope> createState() => _TextControllerScopeState();
}

class _TextControllerScopeState extends State<TextControllerScope> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
