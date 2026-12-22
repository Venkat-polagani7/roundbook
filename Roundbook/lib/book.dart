import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

enum Outcome {
  order('Order taken'),
  followUp('Follow up'),
  noOrder('No order'),
  closed('Shop closed');

  const Outcome(this.label);
  final String label;
}

class Visit {
  final String id, shop, note;
  final DateTime time;
  final Outcome outcome;
  final bool synced;
  const Visit(
    this.id,
    this.shop,
    this.outcome,
    this.note,
    this.time, {
    this.synced = false,
  });

  String encode({bool acknowledged = false}) => jsonEncode({
    'id': id,
    'shop': shop,
    'outcome': outcome.name,
    'note': note,
    'time': time.toUtc().toIso8601String(),
    'synced': synced || acknowledged,
  });

  factory Visit.decode(String raw) {
    final data = jsonDecode(raw);
    return Visit(
      data['id'],
      data['shop'],
      Outcome.values.byName(data['outcome']),
      data['note'],
      DateTime.parse(data['time']).toLocal(),
      synced: data['synced'],
    );
  }
}

typedef Send = Future<void> Function(Visit visit);

// The visit itself is the queue entry. Only publish state after Hive commits.
class Book extends ChangeNotifier {
  final Box<String> box;
  final Send send;
  final Map<String, Visit> _entries;
  Book(this.box, this.send)
    : _entries = {for (final v in box.values.map(Visit.decode)) v.id: v};

  List<Visit> onDay(DateTime day) =>
      _entries.values
          .where(
            (v) =>
                v.time.year == day.year &&
                v.time.month == day.month &&
                v.time.day == day.day,
          )
          .toList()
        ..sort((a, b) => b.time.compareTo(a.time));
  int get pending => _entries.values.where((v) => !v.synced).length;
  String? sending;
  bool failed = false;
  bool _busy = false, _again = false;

  Future<void> add(String shop, Outcome outcome, String note) async {
    if (shop.trim().isEmpty) throw ArgumentError('Enter a shop name');
    final random = Random.secure();
    final id = base64Url.encode(List.generate(16, (_) => random.nextInt(256)));
    final visit = Visit(id, shop.trim(), outcome, note.trim(), DateTime.now());
    await box.put(id, visit.encode());
    _entries[id] = visit;
    notifyListeners();
  }

  // A save or reconnect during an upload requests one more pass.
  Future<void> sync() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        failed = false;
        final queue = _entries.values.where((v) => !v.synced).toList();
        for (final visit in queue) {
          sending = visit.id;
          notifyListeners();
          try {
            await send(visit).timeout(const Duration(seconds: 8));
            final updated = visit.encode(acknowledged: true);
            await box.put(visit.id, updated);
            _entries[visit.id] = Visit.decode(updated);
          } on Exception {
            failed = true;
            break; // Avoid hammering a disconnected endpoint.
          }
        }
      } while (_again);
    } finally {
      sending = null;
      _busy = false;
      notifyListeners();
    }
  }
}
