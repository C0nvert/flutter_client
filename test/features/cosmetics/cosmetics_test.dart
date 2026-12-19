import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxer_app/core/api/fluxer_client_provider.dart';
import 'package:fluxer_app/core/router/fluxer_router.dart';
import 'package:fluxer_app/features/cosmetics/domain/cosmetics.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_image.dart';
import 'package:fluxer_app/features/cosmetics/providers/cosmetics_provider.dart';
import 'package:fluxer_app/material_ui.dart';

class _Server implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];
  int status = 200;
  Map<String, Object?> loadouts = <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Object body = options.path.endsWith('/loadouts')
        ? <String, Object?>{'loadouts': loadouts}
        : options.path == '/cosmetics'
        ? <String, Object?>{
            'can_manage': false,
            'bundles': <Object>[
              _bundle('big', <Object>[_item('1', 'a'), _item('2', 'b')]),
              _bundle('single', <Object>[_item('3', 'a')]),
            ],
          }
        : <String, Object?>{};
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _bundle(String id, List<Object> items) =>
    <String, Object?>{
      'id': id,
      'name': id,
      'preview': null,
      'color': 0x112233,
      'items': items,
    };

Map<String, Object?> _item(String id, String asset) => <String, Object?>{
  'id': id,
  'kind': 'decoration',
  'asset': asset,
  'intro': null,
  'intro_ms': null,
  'still': null,
};

void main() {
  late _Server server;
  late ProviderContainer container;

  setUp(() {
    server = _Server();
    final Dio dio = Dio(BaseOptions(baseUrl: 'https://chat.example/api/v1'))
      ..httpClientAdapter = server;
    container = ProviderContainer(
      overrides: [
        fluxerDioProvider.overrideWithValue(dio),
        fluxerBaseUrlProvider.overrideWithValue('https://chat.example/api/v1'),
        currentUserIdProvider.overrideWithValue('10'),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 150));

  test('loads nameplate videos as moving pictures', () {
    final ImageProvider Function(String) load = container.read(
      cosmeticImageLoaderProvider,
    );
    expect(
      (load('a.png') as CachedNetworkImageProvider).url,
      'https://chat.example/api/v1/cosmetics/assets/a.png',
    );
    expect(
      (load('a.webm') as CachedNetworkImageProvider).url,
      'https://chat.example/api/v1/cosmetics/animations/a.webm?v=2',
    );
    expect(
      (load('${kStillOfVideo}a.webm') as CachedNetworkImageProvider).url,
      'https://chat.example/api/v1/cosmetics/stills/a.webm?v=2',
    );
  });

  test('always sends every field', () {
    expect(CosmeticLoadout.empty.toJson().keys, <String>[
      'decoration',
      'nameplate',
      'effect',
      'frame',
      'name_style',
      'theme',
    ]);
  });

  test('asks for several people at once and then for the items', () async {
    server.loadouts = <String, Object?>{
      '11': <String, Object?>{'decoration': '1'},
    };
    container
      ..listen(wornLoadoutProvider('11'), (_, _) {})
      ..listen(wornLoadoutProvider('12'), (_, _) {})
      ..listen(wornLoadoutProvider('webhook'), (_, _) {});
    await settle();
    expect(server.requests.map((RequestOptions r) => r.path), <String>[
      '/cosmetics/loadouts',
      '/cosmetics',
    ]);
    expect(server.requests.first.queryParameters['user_ids'], '11,12');
    expect(
      container.read(wornLoadoutProvider('11')).worn[WearableKind.decoration],
      '1',
    );
    expect(
      container.read(catalogItemsProvider).map((entry) => entry.bundle.name),
      <String>['big', 'single'],
    );
    expect(container.read(catalogItemsProvider).last.item.id, '3');
  });

  test('takes a change back if the server refuses it', () async {
    container.listen(wornLoadoutProvider('10'), (_, _) {});
    await settle();
    server.status = 500;
    final Future<void> saving = container
        .read(cosmeticsProvider.notifier)
        .wear(CosmeticLoadout.empty.wearing(WearableKind.decoration, '1'));
    expect(
      container.read(wornLoadoutProvider('10')).worn[WearableKind.decoration],
      '1',
    );
    await expectLater(saving, throwsA(isA<DioException>()));
    expect(container.read(wornLoadoutProvider('10')), CosmeticLoadout.empty);
  });

  test('stops asking a server without a shop', () async {
    server.status = 404;
    container.listen(wornLoadoutProvider('11'), (_, _) {});
    await settle();
    container.listen(wornLoadoutProvider('12'), (_, _) {});
    await settle();
    expect(server.requests, hasLength(1));
    expect(container.read(cosmeticsProvider).status, CatalogStatus.unsupported);
  });
}
