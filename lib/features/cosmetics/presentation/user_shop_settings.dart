import 'dart:async';

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluxer_app/core/media/fluxer_media_url.dart';
import 'package:fluxer_app/core/providers/instance/well_known_provider.dart';
import 'package:fluxer_app/core/router/fluxer_router.dart';
import 'package:fluxer_app/core/theme/fluxer_theme_extension.dart';
import 'package:fluxer_app/features/cosmetics/domain/cosmetics.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_image.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_visuals.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetics_text.dart';
import 'package:fluxer_app/features/cosmetics/presentation/nameplate_preview_row.dart';
import 'package:fluxer_app/features/cosmetics/providers/cosmetics_provider.dart';
import 'package:fluxer_app/features/profile/presentation/widgets/identity_avatar.dart';
import 'package:fluxer_app/features/profile/presentation/widgets/popout_frame.dart';
import 'package:fluxer_app/features/settings/presentation/widgets/wide_settings_content_layout.dart';
import 'package:fluxer_app/features/ui/ui.dart';
import 'package:fluxer_app/material_ui.dart';
import 'package:fluxer_app/shared/external_links/external_link_handler.dart';
import 'package:fluxer_app/shared/icons/phosphor.dart';
import 'package:fluxer_app/shared/providers/user_profile.dart';
import 'package:fluxer_dart/export.dart';

const double _kStageHeight = 96;
const double _kTileHeight = 138;
const double _kTileGap = 10;
const double _kPageWidth = 740;
const double _kPartsWidth = 272;
const double _kPreviewMinHeight = 400;
const double _kTwoColumnWidth = 660;
const NameStyle _kFirstNameStyle = NameStyle(
  font: 'default',
  effect: 'gradient',
  first: 0x7C5CFF,
  second: 0xFF5CA8,
);
const ProfileTheme _kFirstTheme = ProfileTheme(
  primary: 0x3B2A7A,
  accent: 0xB0306A,
);

extension on WearableKind {
  String title(CosmeticsText text) => switch (this) {
    WearableKind.decoration => text.decoration,
    WearableKind.nameplate => text.nameplate,
    WearableKind.effect => text.effect,
    WearableKind.frame => text.frame,
  };

  String tab(CosmeticsText text) => switch (this) {
    WearableKind.decoration => text.decorations,
    WearableKind.nameplate => text.nameplates,
    WearableKind.effect => text.effects,
    WearableKind.frame => text.frames,
  };
}

Future<void> _wear(
  BuildContext context,
  WidgetRef ref,
  CosmeticLoadout loadout,
) async {
  final String message = CosmeticsText.of(context).notSaved;
  final toast = ref.read(toastProvider.notifier);
  try {
    await ref.read(cosmeticsProvider.notifier).wear(loadout);
  } on DioException {
    toast.show(
      FluxerToast(message: message, variant: FluxerToastVariant.danger),
    );
  }
}

/// The shop and the editor for everything a person wears.
class UserShopSettings extends ConsumerStatefulWidget {
  const UserShopSettings({
    super.key,
    this.scrollController,
    this.onOpenProfile,
  });

  final ScrollController? scrollController;

  /// Opens the page where the avatar and the banner are changed.
  final VoidCallback? onOpenProfile;

  @override
  ConsumerState<UserShopSettings> createState() => _UserShopSettingsState();
}

class _UserShopSettingsState extends ConsumerState<UserShopSettings> {
  int _page = 0;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>.microtask(() {
        if (mounted) {
          return ref.read(cosmeticsProvider.notifier).loadCatalog();
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CosmeticsText text = CosmeticsText.of(context);
    final CatalogStatus status = ref.watch(
      cosmeticsProvider.select((CosmeticsState state) => state.status),
    );
    final bool hasItems = ref.watch(
      cosmeticsProvider.select(
        (CosmeticsState state) => state.bundles.isNotEmpty,
      ),
    );
    Widget box(Widget child) => SliverToBoxAdapter(child: child);
    final Widget content = switch (status) {
      CatalogStatus.idle || CatalogStatus.loading => box(
        const Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: FluxerLoadingSpinner()),
        ),
      ),
      CatalogStatus.unsupported => box(_Notice(text.unsupported)),
      CatalogStatus.failed => box(
        _Notice(
          text.failed,
          action: FluxerButton.secondary(
            label: text.tryAgain,
            fitContent: true,
            onPressed: () =>
                unawaited(ref.read(cosmeticsProvider.notifier).loadCatalog()),
          ),
        ),
      ),
      CatalogStatus.ready =>
        _page == 0
            ? box(_ProfileStudio(onOpenProfile: widget.onOpenProfile))
            : hasItems
            ? const _Catalog()
            : box(_Notice(text.empty)),
    };
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final EdgeInsets padding = settingsScrollPadding(context);
        final double free =
            constraints.maxWidth - padding.horizontal - _kPageWidth;
        return CustomScrollView(
          controller: widget.scrollController,
          slivers: <Widget>[
            SliverPadding(
              padding:
                  padding +
                  EdgeInsets.symmetric(horizontal: free > 0 ? free / 2 : 0),
              sliver: SliverMainAxisGroup(
                slivers: <Widget>[
                  box(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _PageTabs(
                          labels: <String>[
                            text.yourProfile,
                            CosmeticsText.shop,
                          ],
                          selected: _page,
                          onChanged: (int page) => setState(() => _page = page),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          _page == 0 ? text.profileIntro : text.intro,
                          style: context.textStyles.bodySmall.copyWith(
                            color: context.colors.textPrimaryMuted,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                  content,
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Two halves as wide as the page.
class _PageTabs extends StatelessWidget {
  const _PageTabs({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.backgroundTertiary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          for (final (int index, String label) in labels.indexed)
            Expanded(
              child: FluxerTappable(
                onTap: () => onChanged(index),
                selected: index == selected,
                semanticLabel: label,
                excludeChildSemantics: true,
                focusRingRadius: BorderRadius.circular(8),
                builder: (BuildContext context, Set<WidgetState> states) =>
                    Container(
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: index == selected
                            ? Color.alphaBlend(
                                colors.textPrimary.withValues(alpha: 0.1),
                                colors.backgroundTertiary,
                              )
                            : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        label,
                        style: context.textStyles.label.copyWith(
                          fontWeight: FontWeight.w600,
                          color:
                              index == selected ||
                                  states.contains(WidgetState.hovered)
                              ? colors.textPrimary
                              : colors.textSecondary,
                        ),
                      ),
                    ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, {this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          message,
          style: context.textStyles.bodySmall.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        if (action != null) ...<Widget>[const SizedBox(height: 12), action!],
      ],
    );
  }
}

class _ProfileStudio extends ConsumerWidget {
  const _ProfileStudio({this.onOpenProfile});

  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CosmeticsText text = CosmeticsText.of(context);
    final String? userId = ref.watch(currentUserIdProvider);
    if (userId == null) {
      return const SizedBox.shrink();
    }
    final CosmeticLoadout loadout = ref.watch(wornLoadoutProvider(userId));
    final CurrentUserCachedProfile? profile = ref.watch(
      currentUserCachedProfileProvider,
    );
    final String name = profile?.globalName ?? profile?.username ?? '';
    final String? bannerUrl = FluxerMediaUrl.userBanner(
      userId: userId,
      hash: profile?.banner,
    );
    final VoidCallback? onOpenProfile = this.onOpenProfile;

    Widget itemTile(WearableKind kind, {bool wide = false}) {
      final CosmeticItem? item = ref.watch(
        cosmeticsProvider.select(
          (CosmeticsState state) => state.items[loadout.worn[kind]],
        ),
      );
      return _StudioTile(
        label: kind.title(text),
        wide: wide,
        onTap: () =>
            unawaited(_pickItem(context, ref, kind: kind, userId: userId)),
        builder: (bool hovered) =>
            item == null ? null : _ItemStage(item: item, playing: hovered),
      );
    }

    final Widget parts = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _StudioGroup(
          title: text.nameplate,
          tiles: <Widget>[itemTile(WearableKind.nameplate, wide: true)],
        ),
        _StudioGroup(
          title: text.avatarAndDecoration,
          tiles: <Widget>[
            if (onOpenProfile != null)
              _StudioTile(
                label: text.avatar,
                onTap: onOpenProfile,
                builder: (_) => const Center(child: _OwnAvatar(size: 64)),
              ),
            itemTile(WearableKind.decoration),
          ],
        ),
        _StudioGroup(
          title: text.nameStyle,
          tiles: <Widget>[
            _StudioTile(
              label: text.nameStyle,
              wide: true,
              onTap: () =>
                  unawaited(_pickNameStyle(context, ref, userId: userId)),
              builder: (_) => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: CosmeticName(
                    name,
                    userId: userId,
                    style: context.textStyles.label.copyWith(
                      fontSize: 20,
                      color: context.colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        _StudioGroup(
          title: onOpenProfile == null ? text.colors : text.themeAndBanner,
          tiles: <Widget>[
            _StudioTile(
              label: text.colors,
              onTap: () => unawaited(_pickColors(context, ref, userId: userId)),
              builder: (_) => switch (loadout.theme) {
                final ProfileTheme theme => _ThemePicture(theme),
                null => null,
              },
            ),
            if (onOpenProfile != null)
              _StudioTile(
                label: text.banner,
                onTap: onOpenProfile,
                builder: (_) => bannerUrl == null
                    ? null
                    : SizedBox.expand(
                        child: Image(
                          image: CachedNetworkImageProvider(bannerUrl),
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
              ),
          ],
        ),
        _StudioGroup(
          title: text.effectAndFrame,
          tiles: <Widget>[
            itemTile(WearableKind.effect),
            itemTile(WearableKind.frame),
          ],
        ),
      ],
    );
    final Widget preview = DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.backgroundTertiary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: _ProfilePreview(userId: userId, loadout: loadout),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) =>
          constraints.maxWidth >= _kTwoColumnWidth
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(width: _kPartsWidth, child: parts),
                const SizedBox(width: 24),
                Expanded(
                  child: Align(alignment: Alignment.topCenter, child: preview),
                ),
              ],
            )
          : Column(
              children: <Widget>[preview, const SizedBox(height: 16), parts],
            ),
    );
  }
}

class _OwnAvatar extends ConsumerWidget {
  const _OwnAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? userId = ref.watch(currentUserIdProvider);
    final CurrentUserCachedProfile? profile = ref.watch(
      currentUserCachedProfileProvider,
    );
    // Without the decoration the person wears.
    return CosmeticPreview(
      loadout: CosmeticLoadout.empty,
      child: FluxerAvatar.user(
        userId: userId,
        imageUrl: userId == null
            ? null
            : FluxerMediaUrl.userAvatar(userId: userId, hash: profile?.avatar),
        fallbackText: profile?.globalName ?? profile?.username ?? '',
        avatarColor: profile?.avatarColor,
        showStatus: false,
        size: size,
      ),
    );
  }
}

class _ThemePicture extends StatelessWidget {
  const _ThemePicture(this.theme);

  final ProfileTheme theme;

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = <Color>[
      cosmeticColor(theme.primary),
      cosmeticColor(theme.accent),
    ];
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          for (final Color color in colors)
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
        ],
      ),
    );
  }
}

class _StudioGroup extends StatelessWidget {
  const _StudioGroup({required this.title, required this.tiles});

  final String title;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: context.textStyles.label.copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final (int index, Widget tile) in tiles.indexed) ...<Widget>[
                if (index > 0) const SizedBox(width: 8),
                Expanded(child: tile),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StudioTile extends StatelessWidget {
  const _StudioTile({
    required this.label,
    required this.onTap,
    required this.builder,
    this.wide = false,
  });

  final String label;
  final VoidCallback onTap;

  /// Null shows a plus.
  final Widget? Function(bool hovered) builder;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final BorderRadius radius = BorderRadius.circular(8);
    return FluxerTappable(
      onTap: onTap,
      semanticLabel: label,
      excludeChildSemantics: true,
      focusRingRadius: radius,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hovered = states.contains(WidgetState.hovered);
        return ClipRRect(
          borderRadius: radius,
          child: Container(
            height: wide ? 52 : _kStageHeight,
            color: hovered
                ? Color.alphaBlend(
                    colors.textPrimary.withValues(alpha: 0.06),
                    colors.backgroundTertiary,
                  )
                : colors.backgroundTertiary,
            child:
                builder(hovered) ??
                Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.textPrimary.withValues(alpha: 0.12),
                    ),
                    child: PhosphorIcon(
                      PhosphorIconsBold.plus,
                      size: 16,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
          ),
        );
      },
    );
  }
}

/// A profile card and a list row that wear [loadout].
class _ProfilePreview extends ConsumerStatefulWidget {
  const _ProfilePreview({required this.userId, required this.loadout});

  final String userId;
  final CosmeticLoadout loadout;

  @override
  ConsumerState<_ProfilePreview> createState() => _ProfilePreviewState();
}

class _ProfilePreviewState extends ConsumerState<_ProfilePreview> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CurrentUserCachedProfile? profile = ref.watch(
      currentUserCachedProfileProvider,
    );
    final String name = profile?.globalName ?? profile?.username ?? '';
    final Color accent = Color(
      0xFF000000 |
          (profile?.accentColor ?? profile?.avatarColor ?? 0x4641D9) & 0xFFFFFF,
    );
    final String? avatarUrl = FluxerMediaUrl.userAvatar(
      userId: widget.userId,
      hash: profile?.avatar,
      animated: true,
    );
    return CosmeticPreview(
      loadout: widget.loadout,
      child: Padding(
        // Frames reach past the card.
        padding: const EdgeInsets.fromLTRB(16, 72, 16, 40),
        child: SizedBox(
          width: kUserProfilePopoutWidth,
          child: Column(
            children: <Widget>[
              IgnorePointer(
                child: UserProfilePopoutFrame(
                  userId: widget.userId,
                  minHeight: _kPreviewMinHeight,
                  scrollController: _scrollController,
                  accentColor: accent,
                  bannerUrl: FluxerMediaUrl.userBanner(
                    userId: widget.userId,
                    hash: profile?.banner,
                    animated: true,
                  ),
                  badges: const <ProfileBadgeResponse>[],
                  avatar: UserProfileIdentityAvatar(
                    userId: widget.userId,
                    displayName: name,
                    avatarUrl: avatarUrl,
                    avatarColor: profile?.avatarColor,
                    showStatus: true,
                  ),
                  children: <Widget>[
                    CosmeticName(
                      name,
                      userId: widget.userId,
                      style: context.textStyles.heading.copyWith(
                        color: context.colors.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      profile?.username ?? '',
                      style: context.textStyles.bodySmall.copyWith(
                        color: context.colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 48),
              NameplatePreviewRow(
                userId: widget.userId,
                name: name,
                avatar: FluxerAvatar.user(
                  userId: widget.userId,
                  imageUrl: avatarUrl,
                  fallbackText: name,
                  status: 'online',
                  size: 32,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An item the way it is worn. It stands still until [playing].
class _ItemStage extends StatelessWidget {
  const _ItemStage({required this.item, this.playing = false});

  final CosmeticItem item;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final String? shown =
        playing && !item.isVideo && !MediaQuery.disableAnimationsOf(context)
        ? item.asset
        : item.stillAsset;
    Widget picture({
      BoxFit fit = BoxFit.contain,
      AlignmentGeometry alignment = Alignment.center,
    }) => shown == null
        ? const SizedBox.shrink()
        : CosmeticImage(shown, fit: fit, alignment: alignment);
    switch (item.wearable) {
      case WearableKind.nameplate:
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                height: 36,
                color: colors.backgroundSecondary,
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: NameplateImage(item: item, moving: playing),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: <Widget>[
                            const _OwnAvatar(size: 24),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FractionallySizedBox(
                                widthFactor: 0.4,
                                child: Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: colors.textPrimary.withValues(
                                      alpha: 0.3,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      case WearableKind.decoration:
        return Center(
          child: SizedBox.square(
            dimension: 64,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                const _OwnAvatar(size: 64),
                Positioned(
                  left: -6.4,
                  top: -6.4,
                  right: -6.4,
                  bottom: -6.4,
                  child: picture(),
                ),
              ],
            ),
          ),
        );
      case WearableKind.effect:
        return Center(
          child: SizedBox(
            width: 49,
            height: _kStageHeight,
            child: ColoredBox(
              color: colors.backgroundSecondary,
              child: picture(fit: BoxFit.cover, alignment: Alignment.topCenter),
            ),
          ),
        );
      case WearableKind.frame:
      case null:
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: picture(),
          ),
        );
    }
  }
}

/// A picture with a name below it. [item] is null for "none".
class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.item,
  });

  final CosmeticItem? item;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final BorderRadius radius = BorderRadius.circular(8);
    return FluxerTappable(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      excludeChildSemantics: true,
      focusRingRadius: radius,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hovered = states.contains(WidgetState.hovered);
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: colors.textPrimary.withValues(alpha: hovered ? 0.1 : 0.05),
            borderRadius: radius,
            border: Border.all(
              width: 2,
              color: selected ? colors.brandPrimary : Colors.transparent,
            ),
          ),
          child: Stack(
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: switch (item) {
                      final CosmeticItem item => _ItemStage(
                        item: item,
                        playing: hovered,
                      ),
                      null => Center(
                        child: PhosphorIcon(
                          PhosphorIconsBold.prohibit,
                          size: 24,
                          color: colors.textTertiary,
                        ),
                      ),
                    },
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textStyles.smallText.copyWith(
                        color: colors.textPrimary,
                        fontSize: 13,
                        height: 18 / 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if (selected)
                const PositionedDirectional(top: 2, end: 2, child: _WornMark()),
            ],
          ),
        );
      },
    );
  }
}

class _WornMark extends StatelessWidget {
  const _WornMark();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
    child: PhosphorIcon(
      PhosphorIconsFill.checkCircle,
      size: 18,
      color: context.colors.brandPrimary,
    ),
  );
}

/// As many columns of at least [minWidth] as fit.
class _FillGrid extends SliverGridDelegate {
  const _FillGrid({
    required this.minWidth,
    required this.heightOf,
    this.gap = _kTileGap,
  });

  const _FillGrid.tiles({double minWidth = 136})
    : this(minWidth: minWidth, heightOf: _tileHeight);

  static double _tileHeight(double width) => _kTileHeight;

  final double minWidth;
  final double Function(double width) heightOf;
  final double gap;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final double available = constraints.crossAxisExtent;
    final int columns = ((available + gap) / (minWidth + gap)).floor().clamp(
      1,
      100,
    );
    final double width = (available - gap * (columns - 1)) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisSpacing: gap,
      crossAxisSpacing: gap,
      mainAxisExtent: heightOf(width),
    ).getLayout(constraints);
  }

  @override
  bool shouldRelayout(_FillGrid oldDelegate) =>
      minWidth != oldDelegate.minWidth ||
      heightOf != oldDelegate.heightOf ||
      gap != oldDelegate.gap;
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => FluxerInput(
    hint: CosmeticsText.of(context).search,
    prefixIcon: const PhosphorIcon(PhosphorIconsBold.magnifyingGlass, size: 16),
    autocorrect: false,
    onChanged: onChanged,
  );
}

bool _matches(String name, String search) =>
    name.toLowerCase().contains(search.trim().toLowerCase());

Future<void> _pickItem(
  BuildContext context,
  WidgetRef ref, {
  required WearableKind kind,
  required String userId,
}) {
  return _showEditor(
    context,
    ref,
    userId: userId,
    title: kind.title(CosmeticsText.of(context)),
    editor: (CosmeticLoadout draft, ValueChanged<CosmeticLoadout> onChanged) =>
        _ItemGrid(kind: kind, draft: draft, onChanged: onChanged),
  );
}

class _ItemGrid extends ConsumerStatefulWidget {
  const _ItemGrid({
    required this.kind,
    required this.draft,
    required this.onChanged,
  });

  final WearableKind kind;
  final CosmeticLoadout draft;
  final ValueChanged<CosmeticLoadout> onChanged;

  @override
  ConsumerState<_ItemGrid> createState() => _ItemGridState();
}

class _ItemGridState extends ConsumerState<_ItemGrid> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final CosmeticsText text = CosmeticsText.of(context);
    final String? wornKey = ref
        .watch(
          cosmeticsProvider.select((state) => state.items),
        )[widget.draft.worn[widget.kind]]
        ?.contentKey;
    final List<CatalogItem> items = ref
        .watch(catalogItemsProvider)
        .where(
          (CatalogItem entry) =>
              entry.item.wearable == widget.kind &&
              _matches(entry.bundle.name, _search),
        )
        .toList();
    return Column(
      children: <Widget>[
        _SearchField(
          onChanged: (String value) => setState(() => _search = value),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            gridDelegate: const _FillGrid.tiles(minWidth: 108),
            itemCount: items.length + 1,
            itemBuilder: (BuildContext context, int index) {
              if (index == 0) {
                return _ItemTile(
                  label: text.none,
                  selected: wornKey == null,
                  onTap: () =>
                      widget.onChanged(widget.draft.wearing(widget.kind, null)),
                );
              }
              final CatalogItem entry = items[index - 1];
              return _ItemTile(
                item: entry.item,
                label: entry.bundle.name,
                selected: entry.item.contentKey == wornKey,
                onTap: () => widget.onChanged(
                  widget.draft.wearing(widget.kind, entry.item.id),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> _pickNameStyle(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
}) {
  final CosmeticsText text = CosmeticsText.of(context);
  return _showEditor(
    context,
    ref,
    userId: userId,
    title: text.nameStyle,
    editor: (CosmeticLoadout draft, ValueChanged<CosmeticLoadout> onChanged) {
      final NameStyle? look = draft.nameStyle;
      void change(NameStyle? next) => onChanged(draft.withNameStyle(next));
      return ListView(
        children: <Widget>[
          _Choices(
            title: text.font,
            names: kNameFonts,
            selected: look?.font,
            none: text.none,
            onChanged: (String? font) => change(
              font == null
                  ? null
                  : (look ?? _kFirstNameStyle).copyWith(font: font),
            ),
            styleOf: (String font) =>
                (look ?? _kFirstNameStyle).copyWith(font: font),
          ),
          if (look != null) ...<Widget>[
            const SizedBox(height: 16),
            _Choices(
              title: text.look,
              names: kNameEffects,
              selected: look.effect,
              onChanged: (String? effect) =>
                  change(look.copyWith(effect: effect)),
              styleOf: (String effect) => look.copyWith(effect: effect),
            ),
            const SizedBox(height: 16),
            _ColorPair(
              first: look.first,
              second: look.second,
              onFirst: (int color) => change(look.copyWith(first: color)),
              onSecond: (int color) => change(look.copyWith(second: color)),
            ),
          ],
        ],
      );
    },
  );
}

Future<void> _pickColors(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
}) {
  final CosmeticsText text = CosmeticsText.of(context);
  return _showEditor(
    context,
    ref,
    userId: userId,
    title: text.colors,
    editor: (CosmeticLoadout draft, ValueChanged<CosmeticLoadout> onChanged) {
      final ProfileTheme theme = draft.theme ?? _kFirstTheme;
      return ListView(
        children: <Widget>[
          _ColorPair(
            first: theme.primary,
            second: theme.accent,
            onFirst: (int color) => onChanged(
              draft.withTheme(
                ProfileTheme(primary: color, accent: theme.accent),
              ),
            ),
            onSecond: (int color) => onChanged(
              draft.withTheme(
                ProfileTheme(primary: theme.primary, accent: color),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (draft.theme != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FluxerButton.secondary(
                label: text.none,
                fitContent: true,
                size: FluxerButtonSize.small,
                onPressed: () => onChanged(draft.withTheme(null)),
              ),
            ),
        ],
      );
    },
  );
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.title,
    required this.names,
    required this.selected,
    required this.onChanged,
    required this.styleOf,
    this.none,
  });

  final String title;
  final List<String> names;
  final String? selected;
  final String? none;
  final ValueChanged<String?> onChanged;
  final NameStyle Function(String name) styleOf;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget choice(String label, String? value) {
      final bool active = value == selected;
      return FluxerTappable(
        onTap: () => onChanged(value),
        selected: active,
        semanticLabel: label,
        excludeChildSemantics: true,
        focusRingRadius: context.layout.radiusMd,
        builder: (BuildContext context, Set<WidgetState> states) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: states.contains(WidgetState.hovered)
                ? colors.backgroundTertiary
                : colors.backgroundSecondary,
            borderRadius: context.layout.radiusMd,
            border: Border.all(
              width: 2,
              color: active ? colors.brandPrimary : Colors.transparent,
            ),
          ),
          child: value == null
              ? Text(label, style: context.textStyles.label)
              : StyledName(
                  label,
                  look: styleOf(value),
                  style: context.textStyles.label,
                ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: context.textStyles.label.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            if (none case final String none) choice(none, null),
            for (final String name in names)
              choice(name[0].toUpperCase() + name.substring(1), name),
          ],
        ),
      ],
    );
  }
}

class _ColorPair extends StatelessWidget {
  const _ColorPair({
    required this.first,
    required this.second,
    required this.onFirst,
    required this.onSecond,
  });

  final int first;
  final int second;
  final ValueChanged<int> onFirst;
  final ValueChanged<int> onSecond;

  @override
  Widget build(BuildContext context) {
    final CosmeticsText text = CosmeticsText.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FluxerColorPickerField(
          label: text.firstColor,
          value: first,
          onChanged: onFirst,
        ),
        const SizedBox(height: 12),
        FluxerColorPickerField(
          label: text.secondColor,
          value: second,
          onChanged: onSecond,
        ),
      ],
    );
  }
}

typedef _EditorBuilder =
    Widget Function(
      CosmeticLoadout draft,
      ValueChanged<CosmeticLoadout> onChanged,
    );

/// A dialog where changes show in the preview and are saved with "Apply".
Future<void> _showEditor(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String title,
  required _EditorBuilder editor,
}) async {
  final CosmeticLoadout before = ref.read(cosmeticsProvider).loadoutOf(userId);
  final CosmeticLoadout? next = await showDialog<CosmeticLoadout>(
    context: context,
    builder: (BuildContext context) => _EditorDialog(
      userId: userId,
      title: title,
      before: before,
      editor: editor,
    ),
  );
  if (next != null && next != before && context.mounted) {
    await _wear(context, ref, next);
  }
}

class _EditorDialog extends StatefulWidget {
  const _EditorDialog({
    required this.userId,
    required this.title,
    required this.before,
    required this.editor,
  });

  final String userId;
  final String title;
  final CosmeticLoadout before;
  final _EditorBuilder editor;

  @override
  State<_EditorDialog> createState() => _EditorDialogState();
}

class _EditorDialogState extends State<_EditorDialog> {
  late CosmeticLoadout _draft = widget.before;

  @override
  Widget build(BuildContext context) {
    final CosmeticsText text = CosmeticsText.of(context);
    final colors = context.colors;
    final Size screen = MediaQuery.sizeOf(context);
    final bool wide = screen.width >= 820;
    final Widget editor = widget.editor(
      _draft,
      (CosmeticLoadout draft) => setState(() => _draft = draft),
    );
    final Widget preview = _ProfilePreview(
      userId: widget.userId,
      loadout: _draft,
    );
    return Dialog(
      backgroundColor: colors.backgroundPrimary,
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: context.layout.radiusXl),
      child: SizedBox(
        width: 860,
        height: 740,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                widget.title,
                style: context.textStyles.heading.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
            Expanded(
              child: wide
                  ? Row(
                      children: <Widget>[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 20),
                            child: editor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        SingleChildScrollView(child: preview),
                      ],
                    )
                  : Column(
                      children: <Widget>[
                        Expanded(flex: 2, child: FittedBox(child: preview)),
                        Expanded(
                          flex: 3,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: editor,
                          ),
                        ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  FluxerButton.secondary(
                    label: text.cancel,
                    fitContent: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  FluxerButton.primary(
                    label: text.apply,
                    fitContent: true,
                    onPressed: _draft == widget.before
                        ? null
                        : () => Navigator.of(context).pop(_draft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Catalog extends ConsumerStatefulWidget {
  const _Catalog();

  @override
  ConsumerState<_Catalog> createState() => _CatalogState();
}

class _CatalogState extends ConsumerState<_Catalog> {
  String _search = '';

  /// Null shows the bundles.
  WearableKind? _kind;

  @override
  Widget build(BuildContext context) {
    final CosmeticsText text = CosmeticsText.of(context);
    final String? userId = ref.watch(currentUserIdProvider);
    final CosmeticLoadout loadout = userId == null
        ? CosmeticLoadout.empty
        : ref.watch(wornLoadoutProvider(userId));
    final Map<String, CosmeticItem> known = ref.watch(
      cosmeticsProvider.select((CosmeticsState state) => state.items),
    );
    final List<CatalogItem> items = ref.watch(catalogItemsProvider);
    final List<WearableKind> kinds = <WearableKind>[
      for (final WearableKind kind in WearableKind.values)
        if (items.any((CatalogItem entry) => entry.item.wearable == kind)) kind,
    ];
    final WearableKind? kind = _kind;
    final List<CosmeticBundle> allBundles = ref
        .watch(
          cosmeticsProvider.select((CosmeticsState state) => state.bundles),
        )
        .where(_isBundle)
        .toList();
    final bool canManage = ref.watch(
      cosmeticsProvider.select((CosmeticsState state) => state.canManage),
    );

    final Widget grid;
    if (kind == null) {
      final List<CosmeticBundle> bundles =
          allBundles
              .where((CosmeticBundle bundle) => _matches(bundle.name, _search))
              .toList()
            ..sort(
              (CosmeticBundle a, CosmeticBundle b) =>
                  a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      grid = bundles.isEmpty
          ? SliverToBoxAdapter(child: _Notice(text.nothingFound))
          : SliverGrid.builder(
              gridDelegate: const _FillGrid(
                minWidth: 240,
                heightOf: _BundleCard.heightFor,
                gap: 12,
              ),
              itemCount: bundles.length,
              itemBuilder: (BuildContext context, int index) => _BundleCard(
                bundle: bundles[index],
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => _BundleDialog(bundle: bundles[index]),
                ),
              ),
            );
    } else {
      final String? wornKey = known[loadout.worn[kind]]?.contentKey;
      final List<CatalogItem> shown = items
          .where(
            (CatalogItem entry) =>
                entry.item.wearable == kind &&
                _matches(entry.bundle.name, _search),
          )
          .toList();
      grid = shown.isEmpty
          ? SliverToBoxAdapter(child: _Notice(text.nothingFound))
          : SliverGrid.builder(
              gridDelegate: const _FillGrid.tiles(),
              itemCount: shown.length,
              itemBuilder: (BuildContext context, int index) {
                final CatalogItem entry = shown[index];
                final bool worn = entry.item.contentKey == wornKey;
                return _ItemTile(
                  item: entry.item,
                  label: entry.bundle.name,
                  selected: worn,
                  onTap: () => unawaited(
                    _wear(
                      context,
                      ref,
                      loadout.wearing(kind, worn ? null : entry.item.id),
                    ),
                  ),
                );
              },
            );
    }
    final Widget search = _SearchField(
      onChanged: (String value) => setState(() => _search = value),
    );
    return SliverMainAxisGroup(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (canManage)
                Row(
                  children: <Widget>[
                    Expanded(child: search),
                    const SizedBox(width: 12),
                    FluxerButton.primary(
                      label: text.addZip,
                      icon: PhosphorIconsBold.fileZip,
                      fitContent: true,
                      onPressed: () => unawaited(
                        handleExternalLinkTap(
                          context,
                          ref.read(instanceWebAppBaseUrlProvider),
                          skipWarning: true,
                        ),
                      ),
                    ),
                  ],
                )
              else
                search,
              const SizedBox(height: 16),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  _CategoryPill(
                    label: text.bundles,
                    count: allBundles.length,
                    selected: kind == null,
                    onTap: () => setState(() => _kind = null),
                  ),
                  for (final WearableKind entry in kinds)
                    _CategoryPill(
                      label: entry.tab(text),
                      count: items
                          .where(
                            (CatalogItem item) => item.item.wearable == entry,
                          )
                          .length,
                      selected: kind == entry,
                      onTap: () => setState(() => _kind = entry),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        grid,
      ],
    );
  }
}

bool _isBundle(CosmeticBundle bundle) {
  final int parts = bundle.items
      .where((CosmeticItem item) => item.wearable != null)
      .length;
  return parts > 1 || (parts == 1 && bundle.preview != null);
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final BorderRadius radius = BorderRadius.circular(16);
    final Color foreground = selected ? Colors.white : colors.textPrimary;
    return FluxerTappable(
      onTap: onTap,
      selected: selected,
      semanticLabel: '$label $count',
      excludeChildSemantics: true,
      focusRingRadius: radius,
      builder: (BuildContext context, Set<WidgetState> states) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? colors.brandPrimary
              : colors.textPrimary.withValues(
                  alpha: states.contains(WidgetState.hovered) ? 0.12 : 0.07,
                ),
          borderRadius: radius,
        ),
        child: Text.rich(
          TextSpan(
            text: '$label ',
            children: <InlineSpan>[
              TextSpan(
                text: '$count',
                style: TextStyle(color: foreground.withValues(alpha: 0.7)),
              ),
            ],
          ),
          style: context.textStyles.smallText.copyWith(
            color: foreground,
            fontSize: 13,
            height: 18 / 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// The cover of a bundle, or its first part if there is none.
class _BundlePicture extends ConsumerWidget {
  const _BundlePicture({required this.bundle, this.playing = false});

  final CosmeticBundle bundle;
  final bool playing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget first = _ItemStage(
      item: bundle.items.firstWhere(
        (CosmeticItem item) => item.wearable != null,
        orElse: () => bundle.items.first,
      ),
      playing: playing,
    );
    final String? cover = bundle.preview;
    if (cover == null || cover.endsWith('.mp4')) {
      return first;
    }
    final bool video = cover.endsWith('.webm');
    Widget picture(String asset, Widget fallback) => Image(
      image: cosmeticImageProvider(ref, asset),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      frameBuilder:
          (BuildContext context, Widget child, int? frame, bool synchronous) =>
              frame == null && !synchronous ? fallback : child,
      errorBuilder: (_, _, _) => fallback,
    );
    final Widget still = video
        ? Image(
            image: cosmeticImageProvider(ref, '$kStillOfVideo$cover'),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => first,
          )
        : CosmeticImage(
            cover,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );
    return video && playing && !MediaQuery.disableAnimationsOf(context)
        ? picture(cover, still)
        : still;
  }
}

class _BundleCard extends ConsumerWidget {
  const _BundleCard({required this.bundle, required this.onTap});

  final CosmeticBundle bundle;
  final VoidCallback onTap;

  static double heightFor(double width) => width / 2 + 70;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CosmeticsText text = CosmeticsText.of(context);
    final colors = context.colors;
    final Color color = cosmeticColor(bundle.color);
    final BorderRadius radius = BorderRadius.circular(12);
    final CosmeticLoadout loadout = watchLoadout(
      context,
      ref,
      ref.watch(currentUserIdProvider),
    );
    final Map<String, CosmeticItem> known = ref.watch(
      cosmeticsProvider.select((CosmeticsState state) => state.items),
    );
    final Set<WearableKind> kinds = <WearableKind>{
      for (final CosmeticItem item in bundle.items) ?item.wearable,
    };
    final bool worn = kinds.every(
      (WearableKind kind) =>
          known[loadout.worn[kind]]?.contentKey ==
          bundle.items
              .firstWhere((CosmeticItem item) => item.wearable == kind)
              .contentKey,
    );
    return FluxerTappable(
      onTap: onTap,
      semanticLabel: bundle.name,
      excludeChildSemantics: true,
      focusRingRadius: radius,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hovered = states.contains(WidgetState.hovered);
        return ClipRRect(
          borderRadius: radius,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: hovered ? 0.04 : 0),
            ),
            child: ColoredBox(
              color: colors.backgroundSecondary,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      color.withValues(alpha: 0.3),
                      color.withValues(alpha: 0.08),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AspectRatio(
                      aspectRatio: 2,
                      child: ColoredBox(
                        color: Color.lerp(
                          colors.backgroundTertiary,
                          color,
                          0.2,
                        )!,
                        child: _BundlePicture(bundle: bundle, playing: hovered),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    bundle.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.textStyles.label.copyWith(
                                      color: colors.textPrimary,
                                      fontSize: 16,
                                      height: 22 / 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (worn) const _WornMark(),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              <String>[
                                for (final WearableKind kind in kinds)
                                  kind.title(text),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textStyles.smallText.copyWith(
                                color: colors.textPrimaryMuted,
                                fontSize: 13,
                                height: 18 / 13,
                              ),
                            ),
                          ],
                        ),
                      ),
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
}

class _BundleDialog extends ConsumerWidget {
  const _BundleDialog({required this.bundle});

  final CosmeticBundle bundle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CosmeticsText text = CosmeticsText.of(context);
    final String? userId = ref.watch(currentUserIdProvider);
    if (userId == null) {
      return const SizedBox.shrink();
    }
    final CosmeticLoadout loadout = ref.watch(wornLoadoutProvider(userId));
    final Map<String, CosmeticItem> known = ref.watch(
      cosmeticsProvider.select((CosmeticsState state) => state.items),
    );
    bool isWorn(CosmeticItem item) =>
        known[loadout.worn[item.wearable]]?.contentKey == item.contentKey;
    final Map<WearableKind, CosmeticItem> first =
        <WearableKind, CosmeticItem>{};
    for (final CosmeticItem item in bundle.items) {
      if (item.wearable case final WearableKind kind) {
        first.putIfAbsent(kind, () => item);
      }
    }
    final bool allWorn = first.values.every(isWorn);
    CosmeticLoadout everything() {
      CosmeticLoadout next = loadout;
      for (final MapEntry<WearableKind, CosmeticItem> part in first.entries) {
        next = next.wearing(part.key, allWorn ? null : part.value.id);
      }
      return next;
    }

    return Dialog(
      backgroundColor: context.colors.backgroundPrimary,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: context.layout.radiusXl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 2,
                child: ColoredBox(
                  color: Color.lerp(
                    const Color(0xFF111214),
                    cosmeticColor(bundle.color),
                    0.35,
                  )!,
                  child: _BundlePicture(bundle: bundle, playing: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      bundle.name,
                      style: context.textStyles.heading.copyWith(
                        color: context.colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: _kTileGap,
                      runSpacing: _kTileGap,
                      children: <Widget>[
                        for (final CosmeticItem item in bundle.items)
                          if (item.wearable case final WearableKind kind)
                            SizedBox(
                              width: 136,
                              height: _kTileHeight,
                              child: _ItemTile(
                                item: item,
                                label: kind.title(text),
                                selected: isWorn(item),
                                onTap: () => unawaited(
                                  _wear(
                                    context,
                                    ref,
                                    loadout.wearing(
                                      kind,
                                      isWorn(item) ? null : item.id,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FluxerButton.primary(
                      label: allWorn ? text.takeOff : text.wearAll,
                      onPressed: () =>
                          unawaited(_wear(context, ref, everything())),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
