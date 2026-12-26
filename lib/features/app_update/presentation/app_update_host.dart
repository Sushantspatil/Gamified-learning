import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/app_update_providers.dart';

/// Wraps the signed-in tabs and suggests updating when a newer version of the
/// app is out: when the tabs first appear, and when the app comes back to the
/// front (phones keep apps open for days). Games open on top of the tabs, so
/// the popup never interrupts one.
class AppUpdateHost extends ConsumerStatefulWidget {
  final Widget child;

  const AppUpdateHost({super.key, required this.child});

  @override
  ConsumerState<AppUpdateHost> createState() => _AppUpdateHostState();
}

class _AppUpdateHostState extends ConsumerState<AppUpdateHost>
    with WidgetsBindingObserver {
  /// A check, the popup or Google Play's update screen is in progress.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeSuggest());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _maybeSuggest();
  }

  /// False while a game, another screen or a dialog covers the tabs.
  bool get _tabsOnTop => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _maybeSuggest() async {
    if (_busy || !_tabsOnTop) return;
    _busy = true;
    try {
      final prompt = ref.read(appUpdatePromptProvider);
      final version = await prompt.versionToSuggest();
      // The player may have started a game while Google Play was answering.
      if (version == null) return;
      if (!_tabsOnTop) {
        prompt.askAgainSoon();
        return;
      }
      await _suggest(prompt, version);
    } finally {
      _busy = false;
    }
  }

  Future<void> _suggest(AppUpdatePrompt prompt, int version) async {
    final update = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('app_update_dialog'),
        title: const Text('Update available'),
        content: const Text(
          'A new version of SkillVerse is ready. Update now to get the latest '
          'features and fixes.',
        ),
        actions: [
          TextButton(
            key: const Key('app_update_later'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Later'),
          ),
          FilledButton(
            key: const Key('app_update_now'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    // Also after "Update": if the update goes through, this version is never
    // offered again anyway; if the player backs out, it should not nag.
    prompt.putOff(version);
    if (update != true) return;

    final ok = await prompt.startUpdate();
    if (ok || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'The update could not start. You can update from Google Play.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
