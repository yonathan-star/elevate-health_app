import 'package:flutter/material.dart';

class FeedbackButton extends StatelessWidget {
  const FeedbackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.feedback_outlined),
      tooltip: 'Send Feedback',
      onPressed: () => showDialog(
        context: context,
        builder: (context) => const _FeedbackDialog(),
      ),
    );
  }
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog();

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _controller = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Send Feedback'),
      content: _sent
          ? const Text('Thank you for your feedback!')
          : TextField(
              controller: _controller,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Enter your suggestion or bug report...',
              ),
            ),
      actions: [
        if (!_sent)
          TextButton(
            onPressed: () {
              setState(() => _sent = true);
              // TODO: Send feedback to backend/email/Firestore
            },
            child: const Text('Send'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
