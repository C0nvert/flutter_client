import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The kinds of items a person can wear, with the names the server uses.
enum WearableKind { decoration, nameplate, effect, frame }

const List<String> kNameFonts = <String>[
  'default',
  'bangers',
  'cinzel',
  'orbitron',
  'pacifico',
  'pixel',
  'playfair',
];
const List<String> kNameEffects = <String>[
  'solid',
  'gradient',
  'neon',
  'toon',
  'pop',
];

/// In front of the name of a video it means the still picture of it.
const String kStillOfVideo = 'still:';

List<String> _strings(Object? value) =>
    value is List ? value.whereType<String>().toList() : const <String>[];

int _color(Object? value) => value is num ? value.toInt() & 0xFFFFFF : 0;

@immutable
class CosmeticItem {
  const CosmeticItem({
    required this.id,
    required this.kind,
    required this.asset,
    this.intro,
    this.introDuration = Duration.zero,
    this.still,
    this.loopLayers = const <String>[],
    this.introLayers = const <String>[],
    this.frame = const <String, String>{},
  });

  factory CosmeticItem.fromJson(Map<String, dynamic> json) {
    final Object? frame = json['frame'];
    return CosmeticItem(
      id: json['id'] as String,
      kind: json['kind'] as String,
      asset: json['asset'] as String,
      intro: json['intro'] as String?,
      introDuration: Duration(
        milliseconds: (json['intro_ms'] as num?)?.toInt() ?? 0,
      ),
      still: json['still'] as String?,
      loopLayers: _strings(json['loop_layers']),
      introLayers: _strings(json['intro_layers']),
      frame: <String, String>{
        if (frame is Map)
          for (final MapEntry<Object?, Object?> part in frame.entries)
            if (part.key is String && part.value is String)
              part.key! as String: part.value! as String,
      },
    );
  }

  final String id;
  final String kind;
  final String asset;
  final String? intro;
  final Duration introDuration;
  final String? still;

  /// More images that play together with [asset] or [intro].
  final List<String> loopLayers;
  final List<String> introLayers;

  /// Images around a profile card, with keys such as `front-top`.
  final Map<String, String> frame;

  bool get isVideo => asset.endsWith('.webm') || asset.endsWith('.mp4');

  /// The picture for where nothing should move. Null if there is none.
  String? get stillAsset =>
      still ??
      (asset.endsWith('.webm')
          ? '$kStillOfVideo$asset'
          : isVideo
          ? null
          : asset);

  WearableKind? get wearable => WearableKind.values.asNameMap()[kind];

  /// The same picture has the same key in every bundle.
  String get contentKey => frame.isEmpty
      ? '$kind:$asset'
      : '$kind:${(frame.entries.map((part) => '${part.key}=${part.value}').toList()..sort()).join(',')}';
}

@immutable
class CosmeticBundle {
  const CosmeticBundle({
    required this.id,
    required this.name,
    required this.color,
    required this.items,
    this.preview,
  });

  factory CosmeticBundle.fromJson(Map<String, dynamic> json) => CosmeticBundle(
    id: json['id'] as String,
    name: json['name'] as String,
    color: _color(json['color']),
    preview: json['preview'] as String?,
    items: <CosmeticItem>[
      for (final Object? item in json['items'] as List<dynamic>)
        if (item is Map<String, dynamic>) CosmeticItem.fromJson(item),
    ],
  );

  final String id;
  final String name;
  final int color;
  final String? preview;
  final List<CosmeticItem> items;
}

typedef CatalogItem = ({CosmeticItem item, CosmeticBundle bundle});

@immutable
class NameStyle {
  const NameStyle({
    required this.font,
    required this.effect,
    required this.first,
    required this.second,
  });

  static NameStyle? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final Object? colors = json['colors'];
    if (colors is! List || colors.length < 2) {
      return null;
    }
    return NameStyle(
      font: json['font'] as String? ?? 'default',
      effect: json['effect'] as String? ?? 'solid',
      first: _color(colors[0]),
      second: _color(colors[1]),
    );
  }

  final String font;
  final String effect;
  final int first;
  final int second;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'font': font,
    'effect': effect,
    'colors': <int>[first, second],
  };

  NameStyle copyWith({String? font, String? effect, int? first, int? second}) =>
      NameStyle(
        font: font ?? this.font,
        effect: effect ?? this.effect,
        first: first ?? this.first,
        second: second ?? this.second,
      );
}

@immutable
class ProfileTheme {
  const ProfileTheme({required this.primary, required this.accent});

  static ProfileTheme? fromJson(Object? json) => json is Map
      ? ProfileTheme(
          primary: _color(json['primary']),
          accent: _color(json['accent']),
        )
      : null;

  final int primary;
  final int accent;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'primary': primary,
    'accent': accent,
  };
}

/// Everything a person wears.
@immutable
class CosmeticLoadout {
  const CosmeticLoadout({
    this.worn = const <WearableKind, String>{},
    this.nameStyle,
    this.theme,
  });

  factory CosmeticLoadout.fromJson(Map<String, dynamic> json) =>
      CosmeticLoadout(
        worn: <WearableKind, String>{
          for (final WearableKind kind in WearableKind.values)
            if (json[kind.name] is String) kind: json[kind.name] as String,
        },
        nameStyle: NameStyle.fromJson(json['name_style']),
        theme: ProfileTheme.fromJson(json['theme']),
      );

  static const CosmeticLoadout empty = CosmeticLoadout();

  final Map<WearableKind, String> worn;
  final NameStyle? nameStyle;
  final ProfileTheme? theme;

  CosmeticLoadout wearing(WearableKind kind, String? itemId) => CosmeticLoadout(
    worn: <WearableKind, String>{
      for (final MapEntry<WearableKind, String> entry in worn.entries)
        if (entry.key != kind) entry.key: entry.value,
      kind: ?itemId,
    },
    nameStyle: nameStyle,
    theme: theme,
  );

  CosmeticLoadout withNameStyle(NameStyle? style) =>
      CosmeticLoadout(worn: worn, nameStyle: style, theme: theme);

  CosmeticLoadout withTheme(ProfileTheme? theme) =>
      CosmeticLoadout(worn: worn, nameStyle: nameStyle, theme: theme);

  /// The server wants every field, also the empty ones.
  Map<String, dynamic> toJson() => <String, dynamic>{
    for (final WearableKind kind in WearableKind.values) kind.name: worn[kind],
    'name_style': nameStyle?.toJson(),
    'theme': theme?.toJson(),
  };

  String get _key => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is CosmeticLoadout && other._key == _key;

  @override
  int get hashCode => _key.hashCode;
}
