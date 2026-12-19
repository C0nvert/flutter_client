import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluxer_app/core/api/fluxer_client_provider.dart';
import 'package:fluxer_app/core/router/fluxer_router.dart';
import 'package:fluxer_app/core/talker.dart';
import 'package:fluxer_app/features/cosmetics/domain/cosmetics.dart';

const Duration _kBatchDelay = Duration(milliseconds: 50);
const Duration _kRefreshInterval = Duration(minutes: 1);
const int _kBatchSize = 100;
final RegExp _userIdPattern = RegExp(r'^\d+$');

enum CatalogStatus { idle, loading, ready, failed, unsupported }

@immutable
class CosmeticsState {
  const CosmeticsState({
    this.bundles = const <CosmeticBundle>[],
    this.items = const <String, CosmeticItem>{},
    this.loadouts = const <String, CosmeticLoadout>{},
    this.status = CatalogStatus.idle,
    this.canManage = false,
  });

  final List<CosmeticBundle> bundles;
  final Map<String, CosmeticItem> items;
  final Map<String, CosmeticLoadout> loadouts;
  final CatalogStatus status;

  /// Whether this person may add bundles.
  final bool canManage;

  CosmeticLoadout loadoutOf(String? userId) =>
      loadouts[userId] ?? CosmeticLoadout.empty;

  CosmeticsState copyWith({
    Map<String, CosmeticLoadout>? loadouts,
    CatalogStatus? status,
  }) => CosmeticsState(
    bundles: bundles,
    items: items,
    loadouts: loadouts ?? this.loadouts,
    status: status ?? this.status,
    canManage: canManage,
  );
}

/// The free shop of the server. Servers without one simply show nothing.
class Cosmetics extends Notifier<CosmeticsState> {
  final Map<String, int> _watchers = <String, int>{};
  final Set<String> _pending = <String>{};
  Timer? _batchTimer;
  Timer? _refreshTimer;
  DateTime _lastCatalogLoad = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? _catalogRequest;
  int _saves = 0;

  /// Changes with the server or the account, so late answers can be ignored.
  int _session = 0;

  @override
  CosmeticsState build() {
    ref
      ..watch(fluxerBaseUrlProvider)
      ..watch(currentUserIdProvider)
      ..onDispose(_stopTimers);
    _session++;
    _catalogRequest = null;
    _lastCatalogLoad = DateTime.fromMillisecondsSinceEpoch(0);
    if (_watchers.isNotEmpty) {
      _pending.addAll(_watchers.keys);
      _scheduleBatch();
      _startRefreshing();
    }
    return const CosmeticsState();
  }

  Dio get _dio => ref.read(fluxerDioProvider);

  void _stopTimers() {
    _batchTimer?.cancel();
    _batchTimer = null;
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  void watchUser(String userId) {
    final int count = _watchers[userId] ?? 0;
    _watchers[userId] = count + 1;
    if (count == 0) {
      _pending.add(userId);
      _scheduleBatch();
    }
    _startRefreshing();
  }

  void unwatchUser(String userId) {
    final int remaining = (_watchers[userId] ?? 1) - 1;
    if (remaining > 0) {
      _watchers[userId] = remaining;
      return;
    }
    _watchers.remove(userId);
    if (_watchers.isEmpty) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  void _startRefreshing() {
    _refreshTimer ??= Timer.periodic(_kRefreshInterval, (_) {
      final AppLifecycleState? lifecycle =
          WidgetsBinding.instance.lifecycleState;
      if (lifecycle == AppLifecycleState.hidden ||
          lifecycle == AppLifecycleState.paused) {
        return;
      }
      _pending.addAll(_watchers.keys);
      _scheduleBatch();
    });
  }

  void _scheduleBatch() {
    _batchTimer ??= Timer(_kBatchDelay, () {
      _batchTimer = null;
      unawaited(_flush());
    });
  }

  Future<void> _flush() async {
    final List<String> userIds = _pending
        .where(_userIdPattern.hasMatch)
        .toList();
    _pending.clear();
    if (state.status == CatalogStatus.unsupported ||
        ref.read(currentUserIdProvider) == null) {
      return;
    }
    final int session = _session;
    for (int start = 0; start < userIds.length; start += _kBatchSize) {
      final List<String> chunk = userIds.skip(start).take(_kBatchSize).toList();
      final int savesBefore = _saves;
      try {
        final Response<Map<String, dynamic>> response = await _dio
            .get<Map<String, dynamic>>(
              '/cosmetics/loadouts',
              queryParameters: <String, dynamic>{'user_ids': chunk.join(',')},
            );
        if (!ref.mounted || session != _session) {
          return;
        }
        final Object? found = response.data?['loadouts'];
        final String? ownId = ref.read(currentUserIdProvider);
        final Map<String, CosmeticLoadout> next =
            Map<String, CosmeticLoadout>.of(state.loadouts);
        for (final String userId in chunk) {
          // A slow answer must not undo what the person has just put on.
          if (userId == ownId && savesBefore != _saves) {
            continue;
          }
          final Object? json = found is Map ? found[userId] : null;
          next[userId] = json is Map<String, dynamic>
              ? CosmeticLoadout.fromJson(json)
              : CosmeticLoadout.empty;
        }
        state = state.copyWith(loadouts: next);
      } on DioException catch (error) {
        if (!ref.mounted || session != _session) {
          return;
        }
        if (error.response?.statusCode == 404) {
          state = state.copyWith(status: CatalogStatus.unsupported);
        } else {
          talker.debug('Could not load what people wear: ${error.message}');
        }
        return;
      }
    }
    final bool missing = state.loadouts.values.any(
      (CosmeticLoadout loadout) =>
          loadout.worn.values.any((String id) => !state.items.containsKey(id)),
    );
    if (missing &&
        DateTime.now().difference(_lastCatalogLoad) > _kRefreshInterval ~/ 2) {
      await loadCatalog();
    }
  }

  Future<void> loadCatalog() {
    return _catalogRequest ??= _fetchCatalog().whenComplete(
      () => _catalogRequest = null,
    );
  }

  Future<void> _fetchCatalog() async {
    final int session = _session;
    _lastCatalogLoad = DateTime.now();
    if (state.status != CatalogStatus.ready) {
      state = state.copyWith(status: CatalogStatus.loading);
    }
    try {
      final Response<Map<String, dynamic>> response = await _dio
          .get<Map<String, dynamic>>('/cosmetics');
      if (!ref.mounted || session != _session) {
        return;
      }
      final List<CosmeticBundle> bundles = <CosmeticBundle>[
        for (final Object? bundle
            in response.data?['bundles'] as List<dynamic>? ?? const <dynamic>[])
          if (bundle is Map<String, dynamic>) CosmeticBundle.fromJson(bundle),
      ];
      state = CosmeticsState(
        bundles: bundles,
        items: <String, CosmeticItem>{
          for (final CosmeticBundle bundle in bundles)
            for (final CosmeticItem item in bundle.items) item.id: item,
        },
        loadouts: state.loadouts,
        status: CatalogStatus.ready,
        canManage: response.data?['can_manage'] == true,
      );
    } on DioException catch (error) {
      if (!ref.mounted || session != _session) {
        return;
      }
      if (error.response?.statusCode == 404) {
        state = state.copyWith(status: CatalogStatus.unsupported);
      } else if (state.status != CatalogStatus.ready) {
        state = state.copyWith(status: CatalogStatus.failed);
      }
    }
  }

  /// Shows the change at once and takes it back if the server refuses it.
  Future<void> wear(CosmeticLoadout loadout) async {
    final String? userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return;
    }
    final CosmeticLoadout before = state.loadoutOf(userId);
    final int save = ++_saves;
    final int session = _session;
    _setLoadout(userId, loadout);
    try {
      await _dio.put<void>('/users/@me/cosmetics', data: loadout.toJson());
    } on DioException {
      if (ref.mounted && session == _session && save == _saves) {
        _setLoadout(userId, before);
      }
      rethrow;
    }
  }

  void _setLoadout(String userId, CosmeticLoadout loadout) {
    state = state.copyWith(
      loadouts: <String, CosmeticLoadout>{...state.loadouts, userId: loadout},
    );
  }
}

final NotifierProvider<Cosmetics, CosmeticsState> cosmeticsProvider =
    NotifierProvider<Cosmetics, CosmeticsState>(Cosmetics.new);

final _watchedUserProvider = Provider.autoDispose.family<void, String>((
  Ref ref,
  String userId,
) {
  final Cosmetics cosmetics = ref.read(cosmeticsProvider.notifier)
    ..watchUser(userId);
  ref.onDispose(() => cosmetics.unwatchUser(userId));
});

/// What a person wears. It stays up to date while something listens to it.
final wornLoadoutProvider = Provider.autoDispose
    .family<CosmeticLoadout, String>((Ref ref, String userId) {
      ref.watch(_watchedUserProvider(userId));
      return ref.watch(
        cosmeticsProvider.select(
          (CosmeticsState state) => state.loadoutOf(userId),
        ),
      );
    });

/// Every item once, even if it is in a bundle and on its own.
final catalogItemsProvider = Provider<List<CatalogItem>>((Ref ref) {
  final List<CosmeticBundle> bundles = ref.watch(
    cosmeticsProvider.select((CosmeticsState state) => state.bundles),
  );
  final Map<String, CatalogItem> found = <String, CatalogItem>{};
  for (final CosmeticBundle bundle in bundles) {
    for (final CosmeticItem item in bundle.items) {
      final CatalogItem? known = found[item.contentKey];
      if (known == null || bundle.items.length < known.bundle.items.length) {
        found[item.contentKey] = (item: item, bundle: bundle);
      }
    }
  }
  return found.values.toList()..sort(
    (CatalogItem a, CatalogItem b) =>
        a.bundle.name.toLowerCase().compareTo(b.bundle.name.toLowerCase()),
  );
});

final cosmeticsBaseProvider = Provider<String>((Ref ref) {
  final String base = ref.watch(fluxerBaseUrlProvider);
  return '${base.endsWith('/') ? base.substring(0, base.length - 1) : base}/cosmetics/';
});
