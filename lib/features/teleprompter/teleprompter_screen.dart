import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';

class TeleprompterScreen extends ConsumerStatefulWidget {
  const TeleprompterScreen({super.key});

  @override
  ConsumerState<TeleprompterScreen> createState() =>
      _TeleprompterScreenState();
}

class _TeleprompterScreenState extends ConsumerState<TeleprompterScreen> {
  late final TextEditingController _scriptCtrl;

  @override
  void initState() {
    super.initState();
    _scriptCtrl = TextEditingController(
      text: ref.read(teleprompterProvider).scriptText,
    );
  }

  @override
  void dispose() {
    _scriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _importFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (mounted) {
        showCreatorToast(context, 'Clipboard has no text to paste.',
            isWarning: true);
      }
      return;
    }
    _scriptCtrl.text = text;
    ref
        .read(teleprompterProvider.notifier)
        .update((s) => s.copyWith(scriptText: text));
    if (mounted) {
      showCreatorToast(
          context, 'Pasted ${text.length} characters from clipboard.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tp = ref.watch(teleprompterProvider);
    final tpNotifier = ref.read(teleprompterProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Script Reader')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CreatorSpacing.s16),
          children: [
            CreatorCard(
              child: CreatorToggleRow(
                title: 'Show Script Reader',
                subtitle:
                    'Shown only on your screen while recording — never saved in your video.',
                value: tp.enabled,
                onChanged: (v) =>
                    tpNotifier.update((s) => s.copyWith(enabled: v)),
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Your Script', style: CreatorTypography.title),
                      TextButton.icon(
                        onPressed: _importFromClipboard,
                        icon: const Icon(Icons.content_paste_go_outlined,
                            size: 18),
                        label: const Text('Paste'),
                      ),
                    ],
                  ),
                  const SizedBox(height: CreatorSpacing.s8),
                  TextField(
                    controller: _scriptCtrl,
                    maxLines: 6,
                    style: CreatorTypography.body,
                    decoration: const InputDecoration(
                      hintText: 'Enter or paste your speaking script...',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) =>
                        tpNotifier.update((s) => s.copyWith(scriptText: value)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: CreatorSpacing.s12),
            CreatorCard(
              child: Column(
                children: [
                  CreatorProSlider(
                    label: 'Scroll Speed',
                    valueLabel: '${tp.scrollSpeed.toStringAsFixed(1)}x',
                    value: tp.scrollSpeed,
                    min: 0.4,
                    max: 3.0,
                    onChanged: (v) =>
                        tpNotifier.update((s) => s.copyWith(scrollSpeed: v)),
                  ),
                  CreatorProSlider(
                    label: 'Text Size',
                    valueLabel: '${tp.fontSize.round()} pt',
                    value: tp.fontSize,
                    min: 14,
                    max: 38,
                    onChanged: (v) =>
                        tpNotifier.update((s) => s.copyWith(fontSize: v)),
                  ),
                  CreatorProSlider(
                    label: 'Line Spacing',
                    valueLabel: '${tp.lineHeight.toStringAsFixed(1)}x',
                    value: tp.lineHeight,
                    min: 1.1,
                    max: 2.0,
                    onChanged: (v) =>
                        tpNotifier.update((s) => s.copyWith(lineHeight: v)),
                  ),
                  CreatorProSlider(
                    label: 'Background Darkness',
                    valueLabel: '${(tp.opacity * 100).round()}%',
                    value: tp.opacity,
                    min: 0.25,
                    max: 0.95,
                    onChanged: (v) =>
                        tpNotifier.update((s) => s.copyWith(opacity: v)),
                  ),
                  CreatorToggleRow(
                    title: 'Mirror Text (Glass Teleprompter Rig)',
                    subtitle:
                        'Flips script horizontally only when enabled (off by default for normal reading).',
                    value: tp.mirror,
                    onChanged: (v) =>
                        tpNotifier.update((s) => s.copyWith(mirror: v)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
