import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'book.dart';
import 'storefront.dart';
import 'visit_form.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Hive.initFlutter();
    final box = await Hive.openBox<String>('visits_v1');
    final endpoint = DemoEndpoint();
    runApp(Roundbook(Book(box, endpoint.send), endpoint));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Could not open your visit log. Check device storage and reopen Roundbook.',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DemoEndpoint {
  bool outage = false;
  bool connected = false;
  bool get available => connected && !outage;
  final received = <String, Visit>{};
  Future<void> send(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 750));
    if (!available) throw Exception('Unavailable');
    received[visit.id] = visit;
  }
}

class Roundbook extends StatelessWidget {
  final Book book;
  final DemoEndpoint endpoint;
  const Roundbook(this.book, this.endpoint, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Roundbook',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
        primary: ink,
        surface: paper,
        onSurface: ink,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: ink,
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    home: Today(book, endpoint),
  );
}

class Today extends StatefulWidget {
  final Book book;
  final DemoEndpoint endpoint;
  const Today(this.book, this.endpoint, {super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  Book get book => widget.book;
  DemoEndpoint get api => widget.endpoint;
  late final StreamSubscription<List<ConnectivityResult>> network;
  late final Timer timer;
  late final AppLifecycleListener lifecycle;
  DateTime day = DateTime.now();

  @override
  void initState() {
    super.initState();
    network = Connectivity().onConnectivityChanged.listen(
      updateNetwork,
      onError: (_) => updateNetwork([]),
    );
    lifecycle = AppLifecycleListener(onResume: refresh);
    timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
    refresh();
  }

  Future<void> refresh() async {
    try {
      updateNetwork(await Connectivity().checkConnectivity());
    } on Exception {
      updateNetwork([]);
    }
  }

  void updateNetwork(List<ConnectivityResult> results) {
    if (!mounted) return;
    setState(() {
      day = DateTime.now();
      api.connected = results.any((r) => r != ConnectivityResult.none);
    });
    if (api.available && book.pending > 0) book.sync();
  }

  @override
  void dispose() {
    network.cancel();
    lifecycle.dispose();
    timer.cancel();
    super.dispose();
  }

  Future<void> newVisit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => VisitForm(book)),
    );
    if (!mounted || saved != true) return;
    setState(() => day = DateTime.now());
    if (api.available) book.sync();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final visits = book.onDay(day);
      final pending = book.pending;
      final busy = book.sending != null;
      final status =
          !api.available
              ? 'Offline'
              : busy
              ? 'Syncing'
              : pending > 0
              ? 'Retry sync'
              : 'Up to date';
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 580),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_stories_rounded, color: ink),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'Roundbook',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 19,
                            letterSpacing: -.6,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed:
                            pending > 0 && api.available && !busy
                                ? book.sync
                                : null,
                        style: TextButton.styleFrom(
                          disabledForegroundColor:
                              api.available ? ink : const Color(0xffa04319),
                        ),
                        icon: Icon(
                          api.available
                              ? pending > 0
                                  ? Icons.sync
                                  : Icons.cloud_done_outlined
                              : Icons.cloud_off,
                          size: 18,
                        ),
                        label: Text(status),
                      ),
                      PopupMenuButton<bool>(
                        tooltip: 'Sync demo',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 220),
                        onSelected: (value) {
                          setState(() => api.outage = value);
                          if (api.available) book.sync();
                        },
                        itemBuilder:
                            (_) => [
                              CheckedPopupMenuItem(
                                value: !api.outage,
                                checked: api.outage,
                                child: const Text('Simulate outage'),
                              ),
                            ],
                      ),
                    ],
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: visits.length + 1,
                      itemBuilder: (context, index) {
                        if (index > 0) {
                          final v = visits[index - 1];
                          return VisitTile(v, book.sending == v.id);
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 18),
                            Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatFullDate(day),
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Text(
                              'Today’s visits',
                              style: TextStyle(
                                fontSize: 34,
                                letterSpacing: -1.3,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: ink,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${visits.length}',
                                          style: const TextStyle(
                                            color: paper,
                                            fontSize: 50,
                                            height: 1.1,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          visits.length == 1
                                              ? 'Visit logged'
                                              : 'Visits logged',
                                          style: const TextStyle(
                                            color: paper,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Text(
                                          '$pending pending',
                                          style: const TextStyle(
                                            color: Color(0xffffdb94),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Expanded(
                                    child: AspectRatio(
                                      aspectRatio: 180 / 140,
                                      child: CustomPaint(painter: Storefront()),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!api.available || book.failed || pending > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  !api.available
                                      ? 'Saved on this device. Sync resumes when online.'
                                      : book.failed
                                      ? 'Sync failed. Saved locally. Retrying automatically.'
                                      : 'Syncing saved visits from all days…',
                                ),
                              ),
                            if (visits.isEmpty)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 56),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.route_outlined,
                                        color: ink,
                                        size: 38,
                                      ),
                                      SizedBox(height: 14),
                                      Text(
                                        'Ready for your first stop?',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 19,
                                        ),
                                      ),
                                      SizedBox(height: 6),
                                      Text('Log a visit even without signal.'),
                                    ],
                                  ),
                                ),
                              )
                            else
                              const Padding(
                                padding: EdgeInsets.only(top: 26, bottom: 12),
                                child: Text(
                                  'VISIT LOG',
                                  style: TextStyle(
                                    letterSpacing: 1.8,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: newVisit,
                    icon: const Icon(Icons.add_circle, color: orange),
                    label: const Text('Log a visit'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class VisitTile extends StatelessWidget {
  final Visit visit;
  final bool sending;
  const VisitTile(this.visit, this.sending, {super.key});
  @override
  Widget build(BuildContext context) {
    final v = visit;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  v.shop,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(TimeOfDay.fromDateTime(v.time).format(context)),
            ],
          ),
          if (v.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(v.note),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xffe4f1e7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  v.outcome.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                v.synced
                    ? 'Synced'
                    : sending
                    ? 'Syncing…'
                    : 'Pending',
                style: TextStyle(
                  color: v.synced ? ink : const Color(0xff934117),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
