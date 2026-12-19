import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// An attached image, full screen, with pinch-to-zoom.
class ImageViewerPage extends StatelessWidget {
  const ImageViewerPage({super.key, required this.path, required this.tag});

  final String path;

  /// Same Hero tag as the bubble, so the image flies into place.
  final Object tag;

  static Future<void> open(BuildContext context, String path, Object tag) =>
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          opaque: false,
          transitionDuration: const Duration(milliseconds: 250),
          pageBuilder: (_, _, _) => ImageViewerPage(path: path, tag: tag),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Photos look best on dark, in light mode too: use the app's dark theme.
    return Theme(
      data: AppTheme.dark,
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          appBar: AppBar(
            backgroundColor: Theme.of(context).colorScheme.surface,
          ),
          body: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Center(
              child: InteractiveViewer(
                maxScale: 5,
                child: Hero(tag: tag, child: Image.file(File(path))),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
