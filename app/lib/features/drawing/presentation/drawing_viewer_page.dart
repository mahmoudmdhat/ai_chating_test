import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../l10n/app_localizations.dart';
import '../data/svg_png.dart';

/// A drawing full screen, with pinch-to-zoom and "share as image".
class DrawingViewerPage extends StatefulWidget {
  const DrawingViewerPage({super.key, required this.svg});

  final String svg;

  static Future<void> open(BuildContext context, String svg) =>
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 250),
          pageBuilder: (_, _, _) => DrawingViewerPage(svg: svg),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );

  @override
  State<DrawingViewerPage> createState() => _DrawingViewerPageState();
}

class _DrawingViewerPageState extends State<DrawingViewerPage> {
  bool _sharing = false;

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).exportFailed;
    setState(() => _sharing = true);
    try {
      final file = await writeSvgAsPng(
        widget.svg,
        await getTemporaryDirectory(),
      );
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
      );
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: l10n.shareImage,
            onPressed: _sharing ? null : _share,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: _sharing
                  ? SizedBox.square(
                      key: const ValueKey('busy'),
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : const Icon(Icons.ios_share, key: ValueKey('share')),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: InteractiveViewer(
          maxScale: 6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SvgPicture.string(widget.svg, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}
