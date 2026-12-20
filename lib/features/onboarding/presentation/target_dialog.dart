import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snapcal/core/prefs.dart';
import 'package:snapcal/features/onboarding/domain/target_rules.dart';
import 'package:snapcal/l10n/app_localizations.dart';

/// The one target editor (onboarding and Settings share it, and both go
/// through `checkTarget`): preset chips that fill the field, a field for the
/// user's own number, and a save button. A target under
/// [kMinSuggestedTargetKcal] is only saved after the user confirms the caution;
/// it is never praised.
class TargetEditor extends StatefulWidget {
  const TargetEditor({super.key, required this.onChosen, this.initial});

  final int? initial;

  /// Called with the target the user chose (and confirmed, when it was low).
  final void Function(int target) onChosen;

  @override
  State<TargetEditor> createState() => _TargetEditorState();
}

class _TargetEditorState extends State<TargetEditor> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );
  String? _error;

  /// True while a save (including its caution dialog) is in flight, so a
  /// double tap cannot open two dialogs or call [TargetEditor.onChosen] twice.
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    try {
      await _saveOnce();
    } finally {
      _saving = false;
    }
  }

  Future<void> _saveOnce() async {
    final l = AppLocalizations.of(context);
    final text = _controller.text;
    switch (checkTarget(text)) {
      case TargetCheck.none:
        setState(() => _error = l.targetInvalid);
      case TargetCheck.invalid:
        setState(() => _error = l.targetInvalid);
      case TargetCheck.outOfRange:
        setState(
          () => _error = l.targetOutOfRange(kTargetInputMin, kTargetInputMax),
        );
      case TargetCheck.needsConfirmation:
        setState(() => _error = null);
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l.targetLowCautionTitle),
            content: Text(l.targetLowCautionBody(kMinSuggestedTargetKcal)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l.targetChange),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l.targetUseAnyway),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) {
          widget.onChosen(parseTarget(text)!);
        }
      case TargetCheck.ok:
        setState(() => _error = null);
        widget.onChosen(parseTarget(text)!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in kTargetPresets)
              ActionChip(
                label: Text(preset.toString()),
                onPressed: () => setState(() {
                  _controller.text = preset.toString();
                  _error = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
          ],
          decoration: InputDecoration(
            hintText: l.targetCustomHint,
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(0, 48)),
          ),
          onPressed: _save,
          child: Text(l.targetSave),
        ),
      ],
    );
  }
}

/// Settings: set, change or remove the daily target.
Future<void> showTargetDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => const _TargetDialog(),
);

class _TargetDialog extends ConsumerWidget {
  const _TargetDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final current = ref.watch(onboardingProvider).target;
    return AlertDialog(
      title: Text(l.settingsTarget),
      content: SingleChildScrollView(
        child: TargetEditor(
          initial: current,
          onChosen: (target) {
            ref.read(onboardingProvider.notifier).setTarget(target);
            Navigator.of(context).pop();
          },
        ),
      ),
      actions: [
        if (current != null)
          TextButton(
            onPressed: () {
              ref.read(onboardingProvider.notifier).setTarget(null);
              Navigator.of(context).pop();
            },
            child: Text(l.targetRemove),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.closeLabel),
        ),
      ],
    );
  }
}
