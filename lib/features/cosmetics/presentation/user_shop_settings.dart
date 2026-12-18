import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluxer_app/core/media/fluxer_media_url.dart';
import 'package:fluxer_app/core/router/fluxer_router.dart';
import 'package:fluxer_app/core/theme/fluxer_theme_extension.dart';
import 'package:fluxer_app/features/cosmetics/domain/cosmetics.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_image.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_visuals.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetics_text.dart';
import 'package:fluxer_app/features/cosmetics/providers/cosmetics_provider.dart';
import 'package:fluxer_app/features/profile/presentation/widgets/identity_avatar.dart';
import 'package:fluxer_app/features/profile/presentation/widgets/popout_frame.dart';
import 'package:fluxer_app/features/settings/presentation/widgets/wide_settings_content_layout.dart';
import 'package:fluxer_app/features/ui/ui.dart';
import 'package:fluxer_app/material_ui.dart';
import 'package:fluxer_app/shared/icons/phosphor.dart';
import 'package:fluxer_app/shared/providers/user_profile.dart';
import 'package:fluxer_dart/export.dart';

const double _kTileSize = 112;
const double _kTileGap = 12;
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
  const UserShopSettings({super.key, this.scrollController});

  final ScrollController? scrollController;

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
    final Widget content = switch (status) {
      CatalogStatus.idle || CatalogStatus.loading => const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: FluxerLoadingSpinner()),
      ),
      CatalogStatus.unsupported => _Notice(text.unsupported),
      CatalogStatus.failed => _Notice(
        text.failed,
        action: FluxerButton.secondary(
          label: text.tryAgain,
          fitContent: true,
          onPressed: () =>
              unawaited(ref.read(cosmeticsProvider.notifier).loadCatalog()),
        ),
      ),
      CatalogStatus.ready =>
        _page == 0
            ? const _ProfileStudio()
            : hasItems
            ? const _Catalog()
            : _Notice(text.empty),
    };
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: settingsScrollPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FluxerSegmentedTabs(
            tabs: <FluxerTab>[
              FluxerTab(label: text.yourProfile),
              const FluxerTab(label: CosmeticsText.shop),
            ],
            selectedIndex: _page,
            onChanged: (int page) => setState(() => _page = page),
          ),
          const SizedBox(height: 8),
          Text(
            text.intro,
            style: context.textStyles.bodySmall.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          content,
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
  const _ProfileStudio();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CosmeticsText text = CosmeticsText.of(context);
    final String? userId = ref.watch(currentUserIdProvider);
    if (userId == null) {
      return const SizedBox.shrink();
    }
    final CosmeticLoadout loadout = ref.watch(wornLoadoutProvider(userId));
    final Widget parts = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final WearableKind kind in WearableKind.values)
          _StudioRow(
            label: kind.title(text),
            preview: switch (ref.watch(
              cosmeticsProvider.select(
                (CosmeticsState state) => state.items[loadout.worn[kind]],
              ),
            )) {
              final CosmeticItem item => _ItemPicture(item: item),
              null => null,
            },
            onTap: () =>
                unawaited(_pickItem(context, ref, kind: kind, userId: userId)),
          ),
        _StudioRow(
          label: text.nameStyle,
          preview: switch (loadout.nameStyle) {
            final NameStyle look => Center(
              child: StyledName(
                'Abc',
                look: look,
                style: context.textStyles.label,
              ),
            ),
            null => null,
          },
          onTap: () => unawaited(_pickNameStyle(context, ref, userId: userId)),
        ),
        _StudioRow(
          label: text.colors,
          preview: switch (loadout.theme) {
            final ProfileTheme theme => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    cosmeticColor(theme.primary),
                    cosmeticColor(theme.accent),
                  ],
                ),
              ),
            ),
            null => null,
          },
          onTap: () => unawaited(_pickColors(context, ref, userId: userId)),
        ),
      ],
    );
    final Widget preview = _ProfilePreview(userId: userId, loadout: loadout);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) =>
          constraints.maxWidth >= _kTwoColumnWidth
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: parts),
                const SizedBox(width: 24),
                preview,
              ],
            )
          : Column(
              children: <Widget>[preview, const SizedBox(height: 16), parts],
            ),
    );
  }
}

class _StudioRow extends StatelessWidget {
  const _StudioRow({required this.label, required this.onTap, this.preview});

  final String label;
  final Widget? preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FluxerTappable(
        onTap: onTap,
        semanticLabel: label,
        excludeChildSemantics: true,
        focusRingRadius: context.layout.radiusMd,
        builder: (BuildContext context, Set<WidgetState> states) =>
            DecoratedBox(
              decoration: BoxDecoration(
                color: states.contains(WidgetState.hovered)
                    ? Color.alphaBlend(
                        colors.backgroundModifierHover,
                        colors.backgroundSecondary,
                      )
                    : colors.backgroundSecondary,
                borderRadius: context.layout.radiusMd,
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 96,
                      height: 56,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: ColoredBox(
                          color: colors.backgroundTertiary,
                          child:
                              preview ??
                              Center(
                                child: PhosphorIcon(
                                  PhosphorIconsBold.plus,
                                  size: 16,
                                  color: colors.textTertiary,
                                ),
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: context.textStyles.label.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    PhosphorIcon(
                      PhosphorIconsBold.caretRight,
                      size: 16,
                      color: colors.textPrimaryMuted,
                    ),
                  ],
                ),
              ),
            ),
      ),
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
              NameplateBackground(
                userId: widget.userId,
                borderRadius: context.layout.radiusMd,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: context.colors.backgroundModifierHover,
                    borderRadius: context.layout.radiusMd,
                  ),
                  child: Row(
                    children: <Widget>[
                      FluxerAvatar.user(
                        userId: widget.userId,
                        imageUrl: avatarUrl,
                        fallbackText: name,
                        status: 'online',
                        size: 32,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CosmeticName(
                          name,
                          userId: widget.userId,
                          style: context.textStyles.label.copyWith(
                            color: context.colors.textPrimary,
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
    );
  }
}

class _ItemPicture extends StatelessWidget {
  const _ItemPicture({required this.item, this.playing = false});

  final CosmeticItem item;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    switch (item.wearable) {
      case WearableKind.nameplate:
        return NameplateImage(item: item);
      case WearableKind.effect:
        return CosmeticImage(
          playing ? item.asset : item.still ?? item.asset,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
        );
      case WearableKind.decoration:
      case WearableKind.frame:
      case null:
        return Padding(
          padding: const EdgeInsets.all(4),
          child: CosmeticImage(playing ? item.asset : item.still ?? item.asset),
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
    return FluxerTappable(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      excludeChildSemantics: true,
      focusRingRadius: context.layout.radiusMd,
      builder: (BuildContext context, Set<WidgetState> states) {
        final bool hovered = states.contains(WidgetState.hovered);
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: context.layout.radiusMd,
            border: Border.all(
              width: 2,
              color: selected ? colors.brandPrimary : Colors.transparent,
            ),
          ),
          child: ClipRRect(
            borderRadius: context.layout.radiusMd,
            child: ColoredBox(
              color: hovered
                  ? colors.backgroundTertiary
                  : colors.backgroundSecondary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: switch (item) {
                      final CosmeticItem item => _ItemPicture(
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
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: context.textStyles.smallText.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

SliverGridDelegate _tileGrid([
  double extent = _kTileSize,
  double ratio = 0.9,
]) => SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: extent + _kTileGap,
  mainAxisSpacing: _kTileGap,
  crossAxisSpacing: _kTileGap,
  childAspectRatio: ratio,
);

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
            gridDelegate: _tileGrid(),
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

    final Widget grid;
    if (kind == null) {
      final List<CosmeticBundle> bundles =
          ref
              .watch(
                cosmeticsProvider.select(
                  (CosmeticsState state) => state.bundles,
                ),
              )
              .where(
                (CosmeticBundle bundle) =>
                    bundle.items
                            .where((CosmeticItem item) => item.wearable != null)
                            .length >
                        1 &&
                    _matches(bundle.name, _search),
              )
              .toList()
            ..sort(
              (CosmeticBundle a, CosmeticBundle b) =>
                  a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      grid = bundles.isEmpty
          ? _Notice(text.nothingFound)
          : _LazyGrid(
              extent: 260,
              ratio: 1.35,
              count: bundles.length,
              builder: (int index) => _BundleCard(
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
          ? _Notice(text.nothingFound)
          : _LazyGrid(
              extent: 140,
              ratio: 0.95,
              count: shown.length,
              builder: (int index) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SearchField(
          onChanged: (String value) => setState(() => _search = value),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: FluxerSegmentedTabs(
              tabs: <FluxerTab>[
                FluxerTab(label: text.bundles),
                for (final WearableKind kind in kinds)
                  FluxerTab(label: kind.tab(text)),
              ],
              selectedIndex: kind == null ? 0 : kinds.indexOf(kind) + 1,
              onChanged: (int index) =>
                  setState(() => _kind = index == 0 ? null : kinds[index - 1]),
            ),
          ),
        ),
        const SizedBox(height: 16),
        grid,
      ],
    );
  }
}

/// A grid inside the scrolling settings page. It has a height of its own so
/// that a shop with thousands of items only builds the visible ones.
class _LazyGrid extends StatelessWidget {
  const _LazyGrid({
    required this.extent,
    required this.ratio,
    required this.count,
    required this.builder,
  });

  final double extent;
  final double ratio;
  final int count;
  final Widget Function(int index) builder;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: (MediaQuery.sizeOf(context).height - 280).clamp(320, 1400),
      ),
      child: GridView.builder(
        shrinkWrap: count <= 12,
        gridDelegate: _tileGrid(extent, ratio),
        itemCount: count,
        itemBuilder: (_, int index) => builder(index),
      ),
    );
  }
}

class _BundlePicture extends StatelessWidget {
  const _BundlePicture({required this.bundle});

  final CosmeticBundle bundle;

  @override
  Widget build(BuildContext context) {
    final String? preview = bundle.preview;
    if (preview != null &&
        !preview.endsWith('.webm') &&
        !preview.endsWith('.mp4')) {
      return CosmeticImage(preview, fit: BoxFit.cover);
    }
    return _ItemPicture(
      item: bundle.items.firstWhere(
        (CosmeticItem item) => item.wearable != null,
        orElse: () => bundle.items.first,
      ),
    );
  }
}

class _BundleCard extends StatelessWidget {
  const _BundleCard({required this.bundle, required this.onTap});

  final CosmeticBundle bundle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CosmeticsText text = CosmeticsText.of(context);
    final String parts = <String>{
      for (final CosmeticItem item in bundle.items) ?item.wearable?.title(text),
    }.join(' · ');
    return FluxerTappable(
      onTap: onTap,
      semanticLabel: bundle.name,
      excludeChildSemantics: true,
      focusRingRadius: context.layout.radiusMd,
      builder: (BuildContext context, Set<WidgetState> states) => ClipRRect(
        borderRadius: context.layout.radiusMd,
        child: ColoredBox(
          color: Color.lerp(
            const Color(0xFF111214),
            cosmeticColor(bundle.color),
            states.contains(WidgetState.hovered) ? 0.5 : 0.35,
          )!,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _BundlePicture(bundle: bundle)),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      bundle.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textStyles.label.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      parts,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textStyles.smallText.copyWith(
                        color: Colors.white70,
                      ),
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
                aspectRatio: 16 / 9,
                child: ColoredBox(
                  color: Color.lerp(
                    const Color(0xFF111214),
                    cosmeticColor(bundle.color),
                    0.35,
                  )!,
                  child: _BundlePicture(bundle: bundle),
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
                              width: _kTileSize,
                              height: _kTileSize * 1.1,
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
