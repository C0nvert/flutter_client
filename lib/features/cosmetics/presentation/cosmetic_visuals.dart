import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluxer_app/features/cosmetics/domain/cosmetics.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_image.dart';
import 'package:fluxer_app/material_ui.dart';

const double _kMinDecoratedAvatarSize = 24;
const double _kAlwaysAnimatedAvatarSize = 56;
const double _kDecorationOverhang = 0.1;

/// Frame images are drawn for a card 1200 wide and reach 56 past it on both
/// sides. The top edge of the card lies 412 above the end of the top piece, its
/// bottom edge 212 below the start of the bottom piece.
const double _kFrameCardWidth = 1200;
const double _kFrameOverhang = 56;
const double _kFrameTopInset = 412;
const double _kFrameBottomInset = 212;

/// Some top pieces fade out just before their end.
const double _kFrameOverlap = 10;

class AvatarDecoration extends ConsumerStatefulWidget {
  const AvatarDecoration({
    required this.userId,
    required this.size,
    required this.child,
    super.key,
  });

  final String userId;
  final double size;
  final Widget child;

  @override
  ConsumerState<AvatarDecoration> createState() => _AvatarDecorationState();
}

class _AvatarDecorationState extends ConsumerState<AvatarDecoration> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    if (widget.size < _kMinDecoratedAvatarSize) {
      return widget.child;
    }
    final CosmeticItem? item = watchWornItem(
      context,
      ref,
      widget.userId,
      WearableKind.decoration,
    );
    if (item == null) {
      return widget.child;
    }
    // Many moving pictures at once cost a lot, so small avatars wait for the
    // pointer.
    final bool animate =
        (_hovered || widget.size >= _kAlwaysAnimatedAvatarSize) &&
        !MediaQuery.disableAnimationsOf(context);
    final double overhang = -widget.size * _kDecorationOverhang;
    return MouseRegion(
      opaque: false,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          widget.child,
          Positioned(
            left: overhang,
            top: overhang,
            right: overhang,
            bottom: overhang,
            child: IgnorePointer(
              child: CosmeticImage(
                animate ? item.asset : item.still ?? item.asset,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the nameplate of a person behind a row.
class NameplateBackground extends ConsumerStatefulWidget {
  const NameplateBackground({
    required this.userId,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.alwaysMoving = false,
    super.key,
  });

  final String? userId;
  final Widget child;
  final BorderRadius borderRadius;

  /// Many moving pictures at once cost a lot, so rows in lists wait for the
  /// pointer.
  final bool alwaysMoving;

  @override
  ConsumerState<NameplateBackground> createState() =>
      _NameplateBackgroundState();
}

class _NameplateBackgroundState extends ConsumerState<NameplateBackground> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final CosmeticItem? item = watchWornItem(
      context,
      ref,
      widget.userId,
      WearableKind.nameplate,
    );
    if (item == null) {
      return widget.child;
    }
    final Widget plate = Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: widget.borderRadius,
              child: NameplateImage(
                item: item,
                moving: widget.alwaysMoving || _hovered,
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
    return widget.alwaysMoving
        ? plate
        : MouseRegion(
            opaque: false,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: plate,
          );
  }
}

/// The still picture shows until the moving one has loaded, and stays if the
/// server has none.
class NameplateImage extends ConsumerWidget {
  const NameplateImage({required this.item, this.moving = false, super.key});

  final CosmeticItem item;
  final bool moving;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const BoxFit fit = BoxFit.cover;
    const AlignmentGeometry alignment = AlignmentDirectional.centerEnd;
    final String? stillAsset = item.stillAsset;
    final Widget still = stillAsset == null
        ? const SizedBox.shrink()
        : CosmeticImage(stillAsset, fit: fit, alignment: alignment);
    if (stillAsset != null &&
        (!moving ||
            item.asset.endsWith('.mp4') ||
            MediaQuery.disableAnimationsOf(context))) {
      return still;
    }
    return Image(
      image: cosmeticImageProvider(ref, item.asset),
      fit: fit,
      alignment: alignment,
      excludeFromSemantics: true,
      frameBuilder:
          (BuildContext context, Widget child, int? frame, bool synchronous) =>
              frame == null && !synchronous ? still : child,
      errorBuilder: (_, _, _) => still,
    );
  }
}

/// Plays the intro once and then the loop, on top of a profile.
class ProfileEffect extends ConsumerWidget {
  const ProfileEffect({required this.userId, super.key});

  final String? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CosmeticItem? item = watchWornItem(
      context,
      ref,
      userId,
      WearableKind.effect,
    );
    if (item == null || MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ExcludeSemantics(
        child: EffectPlayer(key: ValueKey<String>(item.id), item: item),
      ),
    );
  }
}

class EffectPlayer extends ConsumerStatefulWidget {
  const EffectPlayer({required this.item, super.key});

  final CosmeticItem item;

  @override
  ConsumerState<EffectPlayer> createState() => _EffectPlayerState();
}

class _EffectPlayerState extends ConsumerState<EffectPlayer> {
  late bool _introDone = widget.item.intro == null;
  bool _introReady = false;
  Timer? _introTimer;

  List<String> get _introAssets => <String>[
    ?widget.item.intro,
    ...widget.item.introLayers,
  ];

  List<String> get _loopAssets => <String>[
    widget.item.asset,
    ...widget.item.loopLayers,
  ];

  @override
  void initState() {
    super.initState();
    if (!_introDone) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_prepare()),
      );
    }
  }

  Future<void> _prepare() async {
    if (!mounted) {
      return;
    }
    final List<ImageProvider> intro = <ImageProvider>[
      for (final String asset in _introAssets)
        cosmeticImageProvider(ref, asset),
    ];
    // A finished picture would stay at its last frame, so it starts anew.
    for (final ImageProvider provider in intro) {
      await provider.evict();
    }
    if (!mounted) {
      return;
    }
    bool failed = false;
    await Future.wait(<Future<void>>[
      for (final ImageProvider provider in intro)
        precacheImage(provider, context, onError: (_, _) => failed = true),
    ]);
    if (!mounted) {
      return;
    }
    if (failed) {
      setState(() => _introDone = true);
      return;
    }
    setState(() => _introReady = true);
    for (final String asset in _loopAssets) {
      unawaited(
        precacheImage(
          cosmeticImageProvider(ref, asset),
          context,
          onError: (_, _) {},
        ),
      );
    }
    _introTimer = Timer(widget.item.introDuration, () {
      if (mounted) {
        setState(() => _introDone = true);
      }
    });
  }

  @override
  void dispose() {
    _introTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<String> assets = _introDone
        ? _loopAssets
        : _introReady
        ? _introAssets
        : const <String>[];
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        for (final String asset in assets)
          CosmeticImage(
            asset,
            key: ValueKey<String>(asset),
            fit: BoxFit.fitWidth,
            alignment: Alignment.topCenter,
          ),
      ],
    );
  }
}

/// Draws the profile frame around a card, part of it behind the card.
class ProfileFrame extends ConsumerWidget {
  const ProfileFrame({required this.userId, required this.child, super.key});

  final String? userId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CosmeticItem? item = watchWornItem(
      context,
      ref,
      userId,
      WearableKind.frame,
    );
    if (item == null || item.frame.isEmpty) {
      return child;
    }
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned.fill(
          child: _FrameSide(side: 'back', parts: item.frame),
        ),
        child,
        Positioned.fill(
          child: _FrameSide(side: 'front', parts: item.frame),
        ),
      ],
    );
  }
}

/// Leaves room for what a frame draws outside a card that is [cardWidth] wide.
class ProfileFrameMargin extends ConsumerWidget {
  const ProfileFrameMargin({
    required this.userId,
    required this.cardWidth,
    required this.child,
    super.key,
  });

  final String? userId;
  final double cardWidth;
  final Widget child;

  static const EdgeInsets _units = EdgeInsets.fromLTRB(
    _kFrameOverhang,
    260,
    _kFrameOverhang,
    150,
  );

  /// The room for a card of width 1.
  static final EdgeInsets perWidth = _units / _kFrameCardWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool framed = watchHasFrame(context, ref, userId);
    return Padding(
      padding: framed ? perWidth * cardWidth : EdgeInsets.zero,
      child: child,
    );
  }
}

bool watchHasFrame(BuildContext context, WidgetRef ref, String? userId) =>
    watchWornItem(context, ref, userId, WearableKind.frame)?.frame.isNotEmpty ??
    false;

class _FrameSide extends ConsumerWidget {
  const _FrameSide({required this.side, required this.parts});

  final String side;
  final Map<String, String> parts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? top = parts['$side-top'];
    final String? bottom = parts['$side-bottom'];
    Widget? middle(String part, ImageRepeat repeat, Alignment alignment) {
      final String? asset = parts['$side-$part'];
      return asset == null
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: cosmeticImageProvider(ref, asset),
                  fit: BoxFit.fitWidth,
                  repeat: repeat,
                  alignment: alignment,
                  onError: (_, _) {},
                ),
              ),
            );
    }

    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double unit = constraints.maxWidth / _kFrameCardWidth;
            final double height = constraints.maxHeight;
            final double overhang = -_kFrameOverhang * unit;
            final double width =
                (_kFrameCardWidth + 2 * _kFrameOverhang) * unit;
            return Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: overhang,
                  right: overhang,
                  top: top == null
                      ? 0
                      : (_kFrameTopInset - _kFrameOverlap) * unit,
                  bottom: bottom == null ? 0 : _kFrameBottomInset * unit,
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        ?middle(
                          'border',
                          ImageRepeat.repeatY,
                          Alignment.topCenter,
                        ),
                        ?middle('rail', ImageRepeat.noRepeat, Alignment.center),
                        ?middle(
                          'toprail',
                          ImageRepeat.noRepeat,
                          Alignment.topCenter,
                        ),
                      ],
                    ),
                  ),
                ),
                if (top != null)
                  Positioned(
                    left: overhang,
                    bottom: height - _kFrameTopInset * unit,
                    width: width,
                    child: CosmeticImage(top, fit: BoxFit.fitWidth),
                  ),
                if (bottom != null)
                  Positioned(
                    left: overhang,
                    top: height - _kFrameBottomInset * unit,
                    width: width,
                    child: CosmeticImage(bottom, fit: BoxFit.fitWidth),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

@visibleForTesting
const Map<String, List<String>> nameFontFamilies = <String, List<String>>{
  'bangers': <String>['FlxBangers', 'FlxBangersLatinExt'],
  'cinzel': <String>['FlxCinzel', 'FlxCinzelLatinExt'],
  'orbitron': <String>['FlxOrbitron'],
  'pacifico': <String>[
    'FlxPacifico',
    'FlxPacificoLatinExt',
    'FlxPacificoCyrillic',
  ],
  'pixel': <String>[
    'FlxPressStart2P',
    'FlxPressStart2PLatinExt',
    'FlxPressStart2PCyrillic',
  ],
  'playfair': <String>[
    'FlxPlayfairDisplay',
    'FlxPlayfairDisplayLatinExt',
    'FlxPlayfairDisplayCyrillic',
  ],
};

Color cosmeticColor(int color) => Color(0xFF000000 | color);

/// A name in the font, colors and effect its owner picked.
class CosmeticName extends ConsumerWidget {
  const CosmeticName(
    this.name, {
    required this.userId,
    required this.style,
    this.maxLines = 1,
    super.key,
  });

  final String name;
  final String? userId;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NameStyle? look = watchLoadout(context, ref, userId).nameStyle;
    if (look == null) {
      return Text(
        name,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    return StyledName(name, look: look, style: style, maxLines: maxLines);
  }
}

class StyledName extends StatelessWidget {
  const StyledName(
    this.name, {
    required this.look,
    required this.style,
    this.maxLines = 1,
    super.key,
  });

  final String name;
  final NameStyle look;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final Color first = cosmeticColor(look.first);
    final Color second = cosmeticColor(look.second);
    final List<String>? families = nameFontFamilies[look.font];
    final double size =
        (style.fontSize ?? 14) * (look.font == 'pixel' ? 0.72 : 1);
    final TextStyle base = style.copyWith(
      color: first,
      fontSize: size,
      fontFamily: families?.first,
      fontFamilyFallback: families == null
          ? null
          : <String>[
              ...families.skip(1),
              ?style.fontFamily,
              ...?style.fontFamilyFallback,
            ],
    );
    Text text(TextStyle style) => Text(
      name,
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
    switch (look.effect) {
      case 'gradient':
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (Rect bounds) => LinearGradient(
            colors: <Color>[first, second],
          ).createShader(bounds),
          child: text(base.copyWith(color: Colors.white)),
        );
      case 'neon':
        return text(
          base.copyWith(
            color: Color.lerp(Colors.white, first, 0.25),
            shadows: <Shadow>[
              Shadow(color: first, blurRadius: size * 0.16),
              Shadow(color: first, blurRadius: size * 0.36),
              Shadow(color: second, blurRadius: size * 0.6),
            ],
          ),
        );
      case 'toon':
        return Stack(
          children: <Widget>[
            ExcludeSemantics(
              child: Text(
                name,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: base.merge(
                  TextStyle(
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = size * 0.18
                      ..strokeJoin = StrokeJoin.round
                      ..color = second,
                  ),
                ),
              ),
            ),
            text(base),
          ],
        );
      case 'pop':
        return text(
          base.copyWith(
            shadows: <Shadow>[
              Shadow(color: second, offset: Offset(size * 0.07, size * 0.07)),
            ],
          ),
        );
      default:
        return text(base);
    }
  }
}

/// The profile colors stay close to the app's own so that text is readable.
Gradient? watchProfileGradient(
  BuildContext context,
  WidgetRef ref,
  String? userId,
) {
  final ProfileTheme? theme = watchLoadout(context, ref, userId).theme;
  if (theme == null) {
    return null;
  }
  final Color base = Theme.of(context).brightness == Brightness.light
      ? Colors.white
      : const Color(0xFF111214);
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Color.lerp(base, cosmeticColor(theme.primary), 0.4)!,
      Color.lerp(base, cosmeticColor(theme.accent), 0.4)!,
    ],
  );
}
