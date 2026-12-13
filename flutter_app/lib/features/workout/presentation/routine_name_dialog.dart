// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class RoutineNameDialog extends StatefulWidget {
  const RoutineNameDialog({
    super.key,
    this.title = '训练模板名称',
    this.initialText = '',
    this.hintText = '例如：上肢训练',
    this.labelText,
  });

  final String title;
  final String initialText;
  final String hintText;
  final String? labelText;

  @override
  State<RoutineNameDialog> createState() => _RoutineNameDialogState();
}

class _RoutineNameDialogState extends State<RoutineNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      decoration: InputDecoration(
        hintText: widget.hintText,
        labelText: widget.labelText,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          final value = _controller.text.trim();
          if (value.isNotEmpty) Navigator.pop(context, value);
        },
        child: const Text('保存'),
      ),
    ],
  );
}
