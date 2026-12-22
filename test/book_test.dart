import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:roundbook/book.dart';
import 'package:roundbook/visit_form.dart';

void main() {
  late Directory dir;
  late Box<String> box;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('roundbook-test');
    Hive.init(dir.path);
    box = await Hive.openBox<String>('visits');
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test(
    'failure survives restart and retry acknowledges the same ID once',
    () async {
      final attempts = <String>[];
      final first = Book(box, (v) async {
        attempts.add(v.id);
        throw Exception('offline');
      });
      await first.add(' Cedar Mart ', Outcome.order, ' 6 boxes ');
      await first.sync();
      expect(first.failed, isTrue);
      expect(first.pending, 1);
      await box.close();
      box = await Hive.openBox<String>('visits');
      final second = Book(box, (v) async {
        attempts.add(v.id);
      });
      final saved = second.onDay(DateTime.now()).single;
      expect(saved.shop, 'Cedar Mart');
      expect(saved.note, '6 boxes');
      expect(saved.outcome, Outcome.order);
      expect(saved.synced, isFalse);
      await second.sync();
      await second.sync();
      expect(attempts, [saved.id, saved.id]);
      await box.close();
      box = await Hive.openBox<String>('visits');
      expect(Book(box, (v) async {}).pending, 0);
    },
  );

  test(
    'a second save during sync is drained without duplicate sends',
    () async {
      final gate = Completer<void>();
      final sent = <String>[];
      final book = Book(box, (v) async {
        sent.add(v.shop);
        await gate.future;
      });
      await book.add('A', Outcome.closed, '');
      final pass = book.sync();
      await book.add('B', Outcome.followUp, '');
      await book.sync();
      gate.complete();
      await pass;
      expect(sent, ['A', 'B']);
      expect(book.pending, 0);
    },
  );

  test('yesterday stays out of today’s list but still syncs', () async {
    final old = Visit(
      'old',
      'A',
      Outcome.order,
      '',
      DateTime(2024, 12, 31, 23, 59),
    );
    await box.put(old.id, old.encode());
    final book = Book(box, (v) async {});
    expect(book.onDay(DateTime(2025, 1, 1)), isEmpty);
    expect(book.pending, 1);
    await book.sync();
    expect(book.onDay(old.time).single.synced, isTrue);
  });

  testWidgets('form rejects blank visits and saves a valid one locally', (
    tester,
  ) async {
    final book = Book(box, (v) async {});
    await tester.pumpWidget(MaterialApp(home: VisitForm(book)));
    await tester.enterText(find.byType(TextFormField).first, '  ');
    await tester.ensureVisible(find.text('Save visit'));
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a shop name'), findsOneWidget);
    expect(find.text('Choose an outcome'), findsOneWidget);
    expect(book.pending, 0);
    await tester.enterText(find.byType(TextFormField).first, 'Willow');
    await tester.tap(find.text('Shop closed'));
    await tester.ensureVisible(find.text('Save visit'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Save visit'));
      await box.flush();
    });
    await tester.pumpAndSettle();
    expect(book.pending, 1);
  });
}
