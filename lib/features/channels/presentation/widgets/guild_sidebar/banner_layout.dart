part of 'guild_sidebar.dart';

const double kGuildSidebarHeaderMinHeight = 56;
const double kGuildSidebarHeaderTopInset = 14;

const double kGuildSidebarScrollIndicatorTopInset =
    kGuildSidebarHeaderMinHeight + 8;

@visibleForTesting
double guildSidebarBannerLayoutWidth(
  BuildContext context,
  BoxConstraints constraints, {
  required double channelSidebarWidth,
}) {
  if (constraints.hasBoundedWidth && constraints.maxWidth > 0) {
    return constraints.maxWidth;
  }
  final layout = context.layout;
  if (isMobileLayout(context)) {
    return math.max(
      channelSidebarWidth,
      MediaQuery.sizeOf(context).width - layout.guildListWidth,
    );
  }
  return channelSidebarWidth;
}

/// Banners wider than usual keep their shape, so that nothing of them is cut
/// off at the sides.
final _guildBannerAspectRatioProvider = FutureProvider.family<double, String>(
  (Ref ref, String url) =>
      guildBannerAspectRatio(CachedNetworkImageProvider(url)),
);

@visibleForTesting
Future<double> guildBannerAspectRatio(ImageProvider image) {
  final Completer<double> completer = Completer<double>();
  final ImageStream stream = image.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  void finish(double ratio) {
    if (!completer.isCompleted) {
      completer.complete(math.max(Breakpoints.guildBannerAspectRatio, ratio));
      stream.removeListener(listener);
    }
  }

  listener = ImageStreamListener((ImageInfo info, bool _) {
    final double ratio = info.image.width / info.image.height;
    info.dispose();
    finish(ratio);
  }, onError: (_, _) => finish(Breakpoints.guildBannerAspectRatio));
  stream.addListener(listener);
  return completer.future;
}

double _watchGuildBannerAspectRatio(WidgetRef ref, Guild? guild) {
  final String? url = guild?.bannerUrl;
  return (url == null
          ? null
          : ref.watch(_guildBannerAspectRatioProvider(url)).value) ??
      Breakpoints.guildBannerAspectRatio;
}

@visibleForTesting
double guildSidebarBannerHeight({
  required double width,
  required double viewportHeight,
  double aspectRatio = Breakpoints.guildBannerAspectRatio,
}) {
  if (width <= 0) {
    return 0;
  }
  final double idealHeight = width / aspectRatio;
  final double viewportCap =
      viewportHeight * Breakpoints.guildBannerMaxViewportHeightFraction;
  return math.max(
    kGuildSidebarHeaderMinHeight,
    math.min(idealHeight, viewportCap),
  );
}
