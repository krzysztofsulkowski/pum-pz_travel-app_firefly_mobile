import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';

class AuthBrand extends StatelessWidget {
  const AuthBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 167,
            width: double.infinity,
            child: SvgPicture.asset(
              'assets/auth/header_decoration.svg',
              fit: BoxFit.cover,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            top: 76 + (MediaQuery.paddingOf(context).top - 24).clamp(0, 40),
          ),
          child: Column(
            children: [
              const Text('Firefly', style: AppTypography.brand),
              Text(
                'dziennik podróży',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontSize: 20, color: AppColors.accent),
              ),
              const SizedBox(height: 22),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.enabled,
    required this.validator,
    this.password = false,
    this.readOnly = false,
    this.last = false,
    this.keyboardType,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.outlined = false,
    this.maxLines = 1,
    this.maxLength,
    this.fillColor,
    this.labelWidget,
  });

  final String fieldKey;
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final FormFieldValidator<String> validator;
  final bool password;
  final bool readOnly;
  final bool last;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final Future<void> Function()? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool outlined;
  final int maxLines;
  final int? maxLength;
  final Color? fillColor;
  final Widget? labelWidget;

  @override
  State<AuthField> createState() => AuthFieldState();
}

class AuthFieldState extends State<AuthField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.labelWidget ??
              Text(
                widget.label,
                style: widget.outlined ? const TextStyle(height: 1.2) : null,
              ),
          const SizedBox(height: 8),
          TextFormField(
            key: ValueKey(widget.fieldKey),
            controller: widget.controller,
            enabled: widget.enabled,
            readOnly: widget.readOnly,
            maxLines: widget.maxLines,
            maxLength: widget.maxLength,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            validator: widget.validator,
            obscureText: widget.password && !_visible,
            enableSuggestions: !widget.password,
            autocorrect: false,
            keyboardType: widget.keyboardType,
            textInputAction: widget.maxLines > 1
                ? TextInputAction.newline
                : widget.last
                ? TextInputAction.done
                : TextInputAction.next,
            autofillHints: widget.autofillHints,
            onFieldSubmitted: (_) {
              if (widget.last) widget.onSubmitted?.call();
            },
            onChanged: widget.onChanged,
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              height: widget.outlined ? 1.2 : null,
            ),
            decoration: InputDecoration(
              isDense: widget.outlined,
              suffixIconConstraints: widget.outlined
                  ? const BoxConstraints(minWidth: 36, minHeight: 36)
                  : null,
              semanticCounterText: widget.label,
              counterText: widget.maxLength == null
                  ? null
                  : 'max ${widget.maxLength} znaków',
              counterStyle: const TextStyle(
                color: Color(0xFF707070),
                fontSize: 13,
              ),
              hintText: widget.label,
              hintStyle: const TextStyle(color: Colors.transparent),
              fillColor:
                  widget.fillColor ??
                  (widget.outlined
                      ? const Color(0xFF202020)
                      : const Color(0xFF3F3F3F)),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: widget.outlined ? 8 : 12,
              ),
              errorMaxLines: 5,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: widget.outlined
                    ? const BorderSide(color: Color(0xFF4A4A4A), width: 1.5)
                    : BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: AppColors.accent),
              ),
              suffixIcon: widget.password
                  ? IconButton(
                      tooltip: _visible ? 'Ukryj hasło' : 'Pokaż hasło',
                      constraints: widget.outlined
                          ? const BoxConstraints.tightFor(width: 36, height: 36)
                          : null,
                      onPressed: widget.enabled
                          ? () => setState(() => _visible = !_visible)
                          : null,
                      icon: Icon(
                        _visible ? Icons.visibility_off : Icons.visibility,
                        size: 20,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
