import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// One app-wide "Done" bar that sits on top of the keyboard, so the keyboard
/// can always be closed (iOS number/phone keyboards have no return key).
///
/// Used in `MaterialApp.builder`. While the keyboard is open, it also adds its
/// own height to `viewInsets.bottom`, so every Scaffold lifts its content above
/// the bar instead of hiding the input under it.
class KeyboardDoneBar extends StatelessWidget {
  const KeyboardDoneBar({super.key, required this.child});

  static const double height = 44;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final isOpen = keyboard > 0;

    // The tree shape never changes (always a Stack), so the app below keeps its state
    // when the keyboard opens or closes.
    return Stack(
      children: [
        MediaQuery(
          data: isOpen
              ? media.copyWith(
                  viewInsets: media.viewInsets.copyWith(
                    bottom: keyboard + height,
                  ),
                )
              : media,
          child: child,
        ),
        if (isOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboard,
            height: height,
            child: const _Bar(),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton(
          onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Text(AppLocalizations.of(context).keyboardDone),
        ),
      ),
    );
  }
}
