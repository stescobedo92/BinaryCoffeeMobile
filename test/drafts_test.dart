import 'dart:convert';
import 'dart:typed_data';

import 'package:binary_coffee_mobile/src/api/binary_coffee_api.dart';
import 'package:binary_coffee_mobile/src/state/drafts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Map<String, dynamic> remoteDraft(String id, String title) => {
    'id': id,
    'attributes': {
      'title': title,
      'body': 'cuerpo',
      'updatedAt': '2026-01-02T10:00:00.000Z',
      'banner': {'data': null},
      'tags': {
        'data': [
          {
            'id': '5',
            'attributes': {'name': 'git'},
          },
        ],
      },
    },
  };

  FakeBackend backendWith(List<Map<String, dynamic>> drafts) => FakeBackend(
    onGraphql: (query, variables, _) {
      if (query.contains('createPost')) {
        return {
          'data': {
            'createPost': {
              'data': {'id': '77'},
            },
          },
        };
      }
      if (query.contains('updatePost')) {
        return {
          'data': {
            'updatePost': {
              'data': {'id': variables['id']},
            },
          },
        };
      }
      if (query.contains('PREVIEW')) {
        return {
          'data': {
            'posts': {'data': drafts},
          },
        };
      }
      return null;
    },
  );

  test('what is being written is saved without asking', () async {
    final drafts = DraftsController(api: backendWith([]).api);
    final draft = drafts.create();
    drafts.edit(draft.copyWith(title: 'Mi idea', body: 'texto a medias'));
    await drafts.flush();

    final restarted = DraftsController(api: backendWith([]).api);
    await restarted.load();

    expect(restarted.all.single.title, 'Mi idea');
    expect(restarted.all.single.body, 'texto a medias');
    expect(restarted.all.single.synced, isFalse);
  });

  test('an untouched draft leaves no trace', () async {
    final drafts = DraftsController(api: backendWith([]).api)..create();
    expect(drafts.all, isEmpty);
  });

  test('is created once in the blog and then updated', () async {
    final backend = backendWith([]);
    final drafts = DraftsController(api: backend.api);
    var draft = drafts.create().copyWith(
      title: 'Titulo',
      body: 'uno',
      tagIds: ['5'],
    );
    drafts.edit(draft);

    draft = await drafts.upload(draft, 'JWT');
    expect(draft.remoteId, '77');
    expect(draft.synced, isTrue);

    drafts.edit(draft.copyWith(body: 'dos'));
    expect(drafts.all.single.synced, isFalse);
    await drafts.upload(drafts.all.single, 'JWT');

    expect(backend.queries.first, contains('createPost'));
    expect(backend.graphqlBodies.first['variables'], {
      'data': {
        'title': 'Titulo',
        'body': 'uno',
        'enable': false,
        'tags': ['5'],
        'banner': null,
      },
    });
    expect(backend.queries.last, contains('updatePost'));
    expect(backend.graphqlBodies.last['variables']['id'], '77');
    expect(backend.graphqlBodies.last['variables']['data']['enable'], isFalse);
    expect(drafts.all, hasLength(1));
  });

  test('changes made while uploading are not marked as uploaded', () async {
    final drafts = DraftsController(api: backendWith([]).api);
    final draft = drafts.create().copyWith(title: 'Titulo', body: 'uno');
    drafts.edit(draft);

    final upload = drafts.upload(draft, 'JWT');
    drafts.edit(draft.copyWith(body: 'uno y dos'));
    await upload;

    expect(drafts.all.single.body, 'uno y dos');
    expect(drafts.all.single.remoteId, '77');
    expect(drafts.all.single.synced, isFalse);
  });

  test('drafts of the blog join the local ones, local changes win', () async {
    final backend = backendWith([
      remoteDraft('1', 'Remoto'),
      remoteDraft('2', 'Viejo'),
    ]);
    final drafts = DraftsController(api: backend.api);
    await drafts.refresh('7', 'JWT');
    final second = drafts.all.firstWhere((draft) => draft.remoteId == '2');
    drafts.edit(second.copyWith(title: 'Nuevo'));

    await drafts.refresh('7', 'JWT');

    expect(
      {for (final draft in drafts.all) draft.remoteId: draft.title},
      {'1': 'Remoto', '2': 'Nuevo'},
    );
    expect(drafts.all.last.tagIds, ['5']);
  });

  test('an image is uploaded with the session of the user', () async {
    late http.BaseRequest sent;
    late String body;
    final api = BinaryCoffeeApi(
      client: MockClient.streaming((request, stream) async {
        sent = request;
        body = latin1.decode(await stream.toBytes());
        return http.StreamedResponse(
          Stream.value(utf8.encode('[{"id": 9, "url": "/uploads/foto.png"}]')),
          200,
        );
      }),
    );

    final image = await api.uploadImage(
      Uint8List.fromList([1, 2, 3]),
      'foto.png',
      'JWT',
    );

    expect(sent.url.toString(), 'https://api.binarycoffee.dev/api/upload');
    expect(sent.headers['Authorization'], 'Bearer JWT');
    expect(body, contains('name="files"; filename="foto.png"'));
    expect(body.toLowerCase(), contains('content-type: image/png'));
    expect(
      (image.id, image.url),
      ('9', 'https://api.binarycoffee.dev/uploads/foto.png'),
    );
  });
}
