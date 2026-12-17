import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

class FireflyConfirmationDialog extends StatelessWidget {
  const FireflyConfirmationDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmKey,
    required this.cancelKey,
    this.confirmStyle,
    this.closeIcon,
    super.key,
  });

  final String title, confirmLabel, confirmKey, cancelKey;
  final Widget message;
  final Widget? closeIcon;
  final ButtonStyle? confirmStyle;

  @override
  Widget build(BuildContext context) => Dialog(
    alignment: const Alignment(0, -0.05),
    backgroundColor: AppColors.navigation,
    insetPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 367),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 32),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 32,
                    child: IconButton(
                      tooltip: 'Zamknij',
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.pop(context, false),
                      icon: closeIcon ?? const Icon(Icons.close, size: 24),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 257),
                  child: message,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      key: ValueKey(cancelKey),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.text,
                      ),
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('ANULUJ'),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: FilledButton(
                      key: ValueKey(confirmKey),
                      style: confirmStyle,
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
