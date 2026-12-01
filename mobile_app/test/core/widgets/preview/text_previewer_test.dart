import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/widgets/preview/text_previewer.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('text_previewer_test_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Widget buildWidget(String? path, {String title = 'test.txt'}) {
    return MaterialApp(
      home: Scaffold(
        body: TextPreviewer(
          filePath: path,
          title: title,
        ),
      ),
    );
  }

  testWidgets('TextPreviewer renders error message when file does not exist',
      (tester) async {
    await tester.pumpWidget(buildWidget('${tempDir.path}/non_existent.txt'));
    await tester.pump();

    expect(find.text('Transcript file not found on device.'), findsOneWidget);
  });

  testWidgets('TextPreviewer displays text content, word count, and copy button',
      (tester) async {
    final txtFile = File('${tempDir.path}/sample.txt');
    txtFile.writeAsStringSync('Good morning OmniDoc voice transcription test.');

    await tester.pumpWidget(buildWidget(txtFile.path));
    await tester.pump();

    expect(
        find.text('Good morning OmniDoc voice transcription test.'), findsOneWidget);
    expect(find.text('6 words'), findsOneWidget);
    expect(find.text('Copy All'), findsOneWidget);
  });
}
