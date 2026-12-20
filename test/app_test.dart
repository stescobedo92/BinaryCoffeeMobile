import 'package:binary_coffee_mobile/main.dart';
import 'package:binary_coffee_mobile/src/models/user_session.dart';
import 'package:binary_coffee_mobile/src/state/app_controller.dart';
import 'package:binary_coffee_mobile/src/state/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

class _Memory implements ArchiveStorage {
  String? content;
  @override
  Future<String?> read() async => content;
  @override
  Future<void> write(String value) async => content = value;
}

void main() {
  final long = [
    '# Inicio',
    for (var i = 0; i < 40; i++) 'Párrafo número $i con bastante texto.',
    '## Instalación',
    for (var i = 0; i < 40; i++) 'Otro párrafo $i con bastante texto.',
    '```\nnpm install\n```',
  ].join('\n\n');

  late FakeBackend backend;
  late AppController controller;

  setUpAll(() => initializeDateFormatting('es'));

  setUp(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in ['events', 'messages']) {
      messenger.setMockMethodCallHandler(
        MethodChannel('com.llfbandit.app_links/$name'),
        (_) async => null,
      );
    }
    SharedPreferences.setMockInitialValues({'languageCode': 'es'});
    FlutterSecureStorage.setMockInitialValues({});
    backend = FakeBackend(
      posts: [
        postJson(
          1,
          title: 'Docker desde cero',
          name: 'docker',
          body: long,
          readingTime: 312,
          tags: ['docker'],
        ),
        postJson(
          2,
          title: 'Redes privadas',
          name: 'redes',
          body: 'Se configura con wireguard.',
          tags: ['docker'],
        ),
      ],
    );
    controller = AppController(api: backend.api, archiveStorage: _Memory());
  });

  Future<void> start(WidgetTester tester, {bool signedIn = false}) async {
    // A phone, with the fonts of the test environment.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.runAsync(controller.init);
    if (signedIn) {
      controller.session = UserSession(id: '7', username: 'ana', jwt: 'JWT');
    }
    await tester.pumpWidget(BinaryCoffeeApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Timers that save with a delay must not outlive the test.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('every tab opens', (tester) async {
    await start(tester);

    await tester.tap(find.text('Explorar'));
    await settle(tester);
    expect(find.text('Artículo del día'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Biblioteca'));
    await settle(tester);
    expect(find.text('Guarda artículos para leerlos después.'), findsOneWidget);
    await tester.tap(find.text('Offline'));
    await settle(tester);
    expect(find.text('2 artículos disponibles sin conexión'), findsOneWidget);
    await tester.tap(find.text('Notas'));
    await settle(tester);
    expect(find.textContaining('pulsa Subrayar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('searching finds words that are only in the body', (
    tester,
  ) async {
    await start(tester);

    await tester.enterText(find.byType(TextField), 'WireGuard');
    await settle(tester);

    expect(find.text('Redes privadas'), findsOneWidget);
    expect(find.text('Docker desde cero'), findsNothing);
    expect(find.textContaining('con wireguard'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an article shows its minutes, outline and related ones', (
    tester,
  ) async {
    await start(tester);
    controller.openRequests.add('docker');
    await settle(tester);

    expect(find.textContaining('5 min lectura'), findsOneWidget);
    expect(find.text('Relacionados', skipOffstage: false), findsOneWidget);

    await tester.tap(find.byIcon(Icons.toc_rounded));
    await settle(tester);
    await tester.tap(find.text('Instalación').last);
    await settle(tester);

    final heading = find.text('Instalación', findRichText: true);
    expect(tester.getTopLeft(heading.first).dy, lessThan(400));
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('reading goes on where it stopped', (tester) async {
    await start(tester);
    controller.openRequests.add('docker');
    await settle(tester);
    final scroll = find.byType(SingleChildScrollView).first;
    await tester.drag(scroll, const Offset(0, -1500));
    await settle(tester);
    final stopped = controller.progress.of('1');
    expect(stopped, inExclusiveRange(.1, .9));

    await tester.pageBack();
    await settle(tester);
    expect(find.text('Continuar leyendo'), findsOneWidget);

    controller.openRequests.add('docker');
    await settle(tester);
    expect(find.text('Sigues donde lo dejaste'), findsOneWidget);
    expect(controller.progress.of('1'), closeTo(stopped, .02));
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    expect(position, isNotNull);
    await finish(tester);
  });

  testWidgets('a short article counts as read when it is opened', (
    tester,
  ) async {
    await start(tester);
    controller.openRequests.add('redes');
    await settle(tester);
    expect(controller.progress.isRead('2'), isTrue);
    await finish(tester);
  });

  testWidgets('a highlight appears in the article and in the library', (
    tester,
  ) async {
    await start(tester);
    await controller.notes.add(
      controller.archive.byName('redes')!,
      quote: 'con wireguard',
    );
    await tester.tap(find.text('Biblioteca'));
    await settle(tester);
    await tester.tap(find.text('Notas'));
    await settle(tester);

    await tester.tap(find.text('con wireguard'));
    await settle(tester);

    expect(find.text('Redes privadas'), findsWidgets);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('a draft is written, previewed and kept', (tester) async {
    await start(tester, signedIn: true);
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);

    await tester.enterText(find.byType(TextField).first, 'Mi artículo');
    await tester.enterText(find.byType(TextField).last, 'Hola **mundo**');
    await settle(tester);
    expect(find.text('Guardado en el dispositivo'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_outlined).last);
    await settle(tester);
    expect(find.text('Mi artículo'), findsOneWidget);
    expect(find.textContaining('mundo', findRichText: true), findsOneWidget);

    await tester.pageBack();
    await settle(tester);
    expect(controller.drafts.all.single.title, 'Mi artículo');
    await finish(tester);
  });

  testWidgets('commenting needs a session and then follows the article', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      (_) async => null,
    );
    await start(tester);
    controller.openRequests.add('redes');
    await settle(tester);
    expect(
      find.text('Inicia sesión para comentar', skipOffstage: false),
      findsOneWidget,
    );

    controller
      ..session = UserSession(id: '7', username: 'ana', jwt: 'JWT')
      ..notifyListeners();
    await settle(tester);
    await tester.ensureVisible(find.byType(TextField).last);
    await tester.enterText(find.byType(TextField).last, 'Gracias');
    await tester.ensureVisible(find.text('Comentar'));
    await settle(tester);
    await tester.tap(find.text('Comentar'));
    await settle(tester);

    final sent = backend.graphqlBodies.lastWhere(
      (body) => (body['query'] as String).contains('createComment'),
    );
    expect(sent['variables'], {
      'data': {'body': 'Gracias', 'post': '2'},
    });
    expect(controller.conversations.isFollowed('2'), isTrue);
    await finish(tester);
  });
}
