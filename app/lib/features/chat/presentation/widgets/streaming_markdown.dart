import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../../drawing/domain/svg_drawings.dart';
import '../../../drawing/presentation/drawing_markdown.dart';
import 'fade_tail.dart';

/// A model reply that types itself out letter by letter, each new letter
/// fading in, at a steady pace that is easy to read.
///
/// The network sends text in uneven bursts. This widget smooths them out:
/// a "head" moves forward at [_baseSpeed] letters per second, and faster when
/// it falls behind, so it never lags far behind the real reply.
///
/// Replies that were already complete when shown (history, scrolled back into
/// view) appear at once. With reduced motion the effect is off.
class StreamingMarkdown extends StatefulWidget {
  const StreamingMarkdown({
    super.key,
    required this.text,
    required this.isStreaming,
    required this.styleSheet,
  });

  final String text;
  final bool isStreaming;
  final MarkdownStyleSheet styleSheet;

  @override
  State<StreamingMarkdown> createState() => _StreamingMarkdownState();
}

class _StreamingMarkdownState extends State<StreamingMarkdown>
    with SingleTickerProviderStateMixin {
  /// Letters per second when keeping up. Calm, comfortable for reading.
  static const _baseSpeed = 30.0;

  /// Never faster than this, however far behind: a long reply takes longer,
  /// but stays readable (Gemini sends big bursts at once).
  static const _maxSpeed = 70.0;

  /// How many letters are fading in at the same time.
  static const _fadeLength = 14;

  /// Backlog is cleared in about 1 / this many seconds.
  static const _catchUpWhileStreaming = 0.5;
  static const _catchUpWhenFinished = 0.8;

  static final _fadeSyntaxes = [FadeSyntax()];
  static final _fadeBuilder = FadeBuilder();
  static const _drawingSyntaxes = [DrawingBlockSyntax()];

  /// The reply with each SVG drawing swapped for a one-line marker, so the
  /// typing runs over a short text (a drawing's code can be many KB).
  DrawingText? _content;
  String? _contentOf;
  bool? _contentStreaming;

  DrawingText get _shown {
    if (_contentOf != widget.text || _contentStreaming != widget.isStreaming) {
      _contentOf = widget.text;
      _contentStreaming = widget.isStreaming;
      _content = splitDrawings(widget.text, isStreaming: widget.isStreaming);
    }
    return _content!;
  }

  /// Created on first use only: finished replies never need one.
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;

  /// Reveal position in UTF-16 units; infinity = everything shown.
  double _head = double.infinity;

  @override
  void initState() {
    super.initState();
    if (widget.isStreaming) {
      _head = 0;
      _start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker?.stop();
      _head = double.infinity;
    }
  }

  @override
  void didUpdateWidget(StreamingMarkdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    // New text arrived, or the reply finished while we were waiting: move on.
    if (_head.isFinite && !(_ticker?.isActive ?? false)) _start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _start() {
    _lastTick = Duration.zero;
    (_ticker ??= createTicker(_onTick)).start();
  }

  /// While streaming, the head may run a little past the text so the newest
  /// letters are already half visible while the next burst is on its way.
  double get _limit => widget.isStreaming
      ? _shown.text.length + _fadeLength / 2
      : _shown.text.length + _fadeLength.toDouble();

  void _onTick(Duration elapsed) {
    final seconds = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;

    final backlog = _shown.text.length - _head;
    final catchUp = widget.isStreaming
        ? _catchUpWhileStreaming
        : _catchUpWhenFinished;
    final speed = (backlog * catchUp).clamp(_baseSpeed, _maxSpeed);
    final head = math.min(_limit, _head + speed * seconds);

    if (head >= _limit) {
      _ticker!.stop();
      if (!widget.isStreaming) {
        setState(() => _head = double.infinity); // done: plain Markdown again
        return;
      }
    }
    // The text on screen only changes when a new letter is reached, so a
    // 120 Hz phone does not re-parse the Markdown on every frame.
    final newLetter = head.floor() != _head.floor();
    _head = head;
    if (newLetter) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final text = shown.text;
    final animating = _head.isFinite;
    final showCursor = widget.isStreaming;

    var data = text;
    if (animating) {
      var cut = math.min(_head, text.length.toDouble()).floor();
      // Never cut an emoji (surrogate pair) in half.
      if (cut > 0 && cut < text.length && _isHighSurrogate(text, cut - 1)) {
        cut--;
      }
      data = markFadingTail(
        text.substring(0, cut),
        head: _head,
        fadeLength: _fadeLength,
      );
    }
    if (showCursor) data = '$data ▍';

    return MarkdownBody(
      data: data,
      styleSheet: widget.styleSheet,
      inlineSyntaxes: animating ? _fadeSyntaxes : null,
      blockSyntaxes: shown.drawings.isEmpty ? null : _drawingSyntaxes,
      builders: {
        if (animating) 'fade': _fadeBuilder,
        if (shown.drawings.isNotEmpty)
          'drawing': DrawingBuilder(shown.drawings),
      },
    );
  }

  static bool _isHighSurrogate(String text, int index) {
    final unit = text.codeUnitAt(index);
    return unit >= 0xD800 && unit <= 0xDBFF;
  }
}
