import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/text_direction.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../ocr/presentation/ocr_cubit.dart';
import '../../../ocr/presentation/ocr_state.dart';
import '../cubit/voice_cubit.dart';
import '../image_viewer_page.dart';
import '../cubit/voice_state.dart';
import 'attachment_preview.dart';
import 'voice_recording_bar.dart';

/// 📎 + the text field + one round button.
///
/// The picked image has an "Extract text" button (OC-1): the text it finds
/// goes into the field, like a voice transcript.
///
/// The button is Stop while a reply arrives, ✓ while recording, Send when
/// there is text or an image, and 🎤 when the field is empty.
class ChatInput extends StatefulWidget {
  const ChatInput({
    super.key,
    required this.isStreaming,
    required this.onSend,
    required this.onStop,
  });

  final bool isStreaming;
  final void Function(String text, Uint8List? image) onSend;
  final VoidCallback onStop;

  /// The backend's limit for one image (Chat:MaxImageBytes, IM-2).
  static const maxImageBytes = 4000000;

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final _controller = TextEditingController();
  Uint8List? _image;

  /// The picked file, for on-device OCR (OC-3 reads a path).
  String? _imagePath;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasContent => _controller.text.trim().isNotEmpty || _image != null;

  void _send() {
    if (!_hasContent || widget.isStreaming) return;
    widget.onSend(_controller.text.trim(), _image);
    _controller.clear();
    _removeImage();
  }

  void _removeImage() {
    context.read<OcrCubit>().cancel();
    setState(() {
      _image = null;
      _imagePath = null;
    });
  }

  Future<void> _pickImage() async {
    final l10n = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.camera),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.gallery),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      // IM-2: image_picker scales it down and re-encodes it as JPEG.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > ChatInput.maxImageBytes) {
        return _showMessage(l10n.imageTooLarge);
      }
      context.read<OcrCubit>().cancel(); // a new image: drop the old reading
      setState(() {
        _image = bytes;
        _imagePath = file.path;
      });
    } on PlatformException catch (e) {
      // No camera (simulator), or access refused.
      debugPrint('ChatInput: could not pick an image: $e');
      if (mounted) _showMessage(l10n.imagePickFailed);
    }
  }

  /// VO-1: the transcript goes into the field for the user to check.
  void _onVoice(BuildContext context, VoiceState voice) {
    final l10n = AppLocalizations.of(context);
    if (voice.text case final text?) return _addToField(text, separator: ' ');
    switch (voice.notice) {
      case VoiceNotice.micDenied:
        _showMessage(l10n.micDenied);
      case VoiceNotice.noSpeech:
        _showMessage(l10n.voiceEmpty);
      case VoiceNotice.failed:
        _showMessage(l10n.voiceFailed);
      case null:
        break;
    }
  }

  /// OC-4: the extracted text goes into the field for the user to edit.
  void _onOcr(BuildContext context, OcrState ocr) {
    final l10n = AppLocalizations.of(context);
    if (ocr.text case final text?) return _addToField(text, separator: '\n');
    switch (ocr.notice) {
      case OcrNotice.noText:
        _showMessage(l10n.ocrNoText);
      case OcrNotice.failed:
        _showMessage(l10n.ocrFailed);
      case null:
        break;
    }
  }

  void _addToField(String text, {required String separator}) {
    final current = _controller.text.trimRight();
    _controller.text = current.isEmpty ? text : '$current$separator$text';
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  }

  void _showMessage(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final voice = context.read<VoiceCubit>();

    return BlocListener<OcrCubit, OcrState>(
      listenWhen: (previous, current) => previous.event != current.event,
      listener: _onOcr,
      child: BlocConsumer<VoiceCubit, VoiceState>(
        listenWhen: (previous, current) => previous.event != current.event,
        listener: _onVoice,
        builder: (context, voiceState) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 8, 8, 12),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              final busyVoice = voiceState.isBusy;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Show/hide the preview with a smooth size change.
                  AnimatedSize(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    alignment: AlignmentDirectional.bottomStart,
                    child: _image == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              12,
                              8,
                              0,
                              8,
                            ),
                            child: BlocBuilder<OcrCubit, OcrState>(
                              builder: (context, ocr) => AttachmentPreview(
                                bytes: _image!,
                                onRemove: _removeImage,
                                isExtracting: ocr.isRunning,
                                heroTag: _imagePath == null
                                    ? null
                                    : 'attachment-$_imagePath',
                                onOpen: _imagePath == null
                                    ? null
                                    : () => ImageViewerPage.open(
                                        context,
                                        _imagePath!,
                                        'attachment-$_imagePath',
                                      ),
                                onExtract: _imagePath == null
                                    ? null
                                    : () => context.read<OcrCubit>().recognize(
                                        _imagePath!,
                                      ),
                              ),
                            ),
                          ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: l10n.attachImage,
                        onPressed: busyVoice ? null : _pickImage,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: busyVoice
                              ? VoiceRecordingBar(
                                  key: const ValueKey('voice'),
                                  state: voiceState,
                                  onCancel: voice.cancel,
                                )
                              : TextField(
                                  key: const ValueKey('field'),
                                  controller: _controller,
                                  // L10N-3: the field flips with the first letter.
                                  textDirection: textDirectionOf(value.text),
                                  minLines: 1,
                                  maxLines: 5,
                                  keyboardType: TextInputType.multiline,
                                  textInputAction: TextInputAction.newline,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  decoration: InputDecoration(
                                    hintText: l10n.inputHint,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _actionButton(l10n, voice, voiceState),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _actionButton(
    AppLocalizations l10n,
    VoiceCubit voice,
    VoiceState voiceState,
  ) {
    final Widget button;
    if (widget.isStreaming) {
      button = IconButton.filled(
        key: const ValueKey('stop'),
        tooltip: l10n.stop,
        onPressed: widget.onStop,
        icon: const Icon(Icons.stop_rounded),
      );
    } else if (voiceState.isBusy) {
      button = IconButton.filled(
        key: const ValueKey('voice-stop'),
        tooltip: l10n.voiceStop,
        // While transcribing there is nothing to press.
        onPressed: voiceState.isRecording ? voice.toggle : null,
        icon: const Icon(Icons.check_rounded),
      );
    } else if (_hasContent) {
      button = IconButton.filled(
        key: const ValueKey('send'),
        tooltip: l10n.send,
        onPressed: _send,
        icon: const Icon(Icons.arrow_upward_rounded),
      );
    } else {
      button = IconButton.filled(
        key: const ValueKey('mic'),
        tooltip: l10n.voiceStart,
        onPressed: voice.toggle,
        icon: const Icon(Icons.mic_none_rounded),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: button,
    );
  }
}
