import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluxer_app/features/cosmetics/domain/cosmetics.dart';
import 'package:fluxer_app/features/cosmetics/providers/cosmetics_provider.dart';
import 'package:fluxer_app/material_ui.dart';

/// Shows what is inside it with these items on, to try something before saving.
class CosmeticPreview extends InheritedWidget {
  const CosmeticPreview({
    required this.loadout,
    required super.child,
    super.key,
  });

  final CosmeticLoadout loadout;

  static CosmeticLoadout? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CosmeticPreview>()?.loadout;

  @override
  bool updateShouldNotify(CosmeticPreview oldWidget) =>
      loadout != oldWidget.loadout;
}

CosmeticLoadout watchLoadout(
  BuildContext context,
  WidgetRef ref,
  String? userId,
) {
  final CosmeticLoadout? preview = CosmeticPreview.maybeOf(context);
  if (preview != null) {
    return preview;
  }
  return userId == null || userId.isEmpty
      ? CosmeticLoadout.empty
      : ref.watch(wornLoadoutProvider(userId));
}

CosmeticItem? watchWornItem(
  BuildContext context,
  WidgetRef ref,
  String? userId,
  WearableKind kind,
) {
  final String? id = watchLoadout(context, ref, userId).worn[kind];
  return id == null
      ? null
      : ref.watch(
          cosmeticsProvider.select((CosmeticsState state) => state.items[id]),
        );
}

/// Tests replace this to read pictures from disk.
final cosmeticImageLoaderProvider = Provider<ImageProvider Function(String)>((
  Ref ref,
) {
  final String base = ref.watch(cosmeticsBaseProvider);
  // The video player can't show videos with transparency, so the server makes
  // pictures from them. The number goes up when it makes them in a better way.
  return (String asset) => CachedNetworkImageProvider(
    asset.startsWith(kStillOfVideo)
        ? '${base}stills/${asset.substring(kStillOfVideo.length)}?v=2'
        : asset.endsWith('.webm')
        ? '${base}animations/$asset?v=2'
        : '${base}assets/$asset',
  );
});

ImageProvider cosmeticImageProvider(WidgetRef ref, String asset) =>
    ref.watch(cosmeticImageLoaderProvider)(asset);

class CosmeticImage extends ConsumerWidget {
  const CosmeticImage(
    this.asset, {
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.width,
    this.height,
    super.key,
  });

  final String asset;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Image(
      image: cosmeticImageProvider(ref, asset),
      fit: fit,
      alignment: alignment,
      width: width,
      height: height,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}
