import 'dart:async';

import 'package:ai_assistant/features/export/domain/reply_exporter.dart';
import 'package:ai_assistant/features/export/presentation/export_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeExporter implements ReplyExporter {
  final calls = <String>[];
  Completer<void> done = Completer<void>();

  @override
  Future<void> exportPdf(String markdown) {
    calls.add(markdown);
    return done.future;
  }
}

void main() {
  late _FakeExporter exporter;
  late ExportCubit cubit;

  setUp(() {
    exporter = _FakeExporter();
    cubit = ExportCubit(exporter);
  });

  test('busy while the file is built, then idle', () async {
    final future = cubit.exportPdf(messageId: 'm1', markdown: '# Hi');
    expect(cubit.state.busyMessageId, 'm1');

    exporter.done.complete();
    await future;

    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.failed, 0);
    expect(exporter.calls, ['# Hi']);
  });

  test('a second tap while busy does nothing', () async {
    final first = cubit.exportPdf(messageId: 'm1', markdown: 'a');
    await cubit.exportPdf(messageId: 'm2', markdown: 'b');
    expect(exporter.calls, ['a']);
    expect(cubit.state.busyMessageId, 'm1');
    exporter.done.complete();
    await first;
  });

  test('a failure bumps the failure counter once', () async {
    final future = cubit.exportPdf(messageId: 'm1', markdown: 'a');
    exporter.done.completeError(const ExportException('boom'));
    await future;

    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.failed, 1);
  });

  test('no emit after close', () async {
    final future = cubit.exportPdf(messageId: 'm1', markdown: 'a');
    await cubit.close();
    exporter.done.complete();
    await expectLater(future, completes);
  });
}
