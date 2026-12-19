import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluxer_app/features/chat/domain/message.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_visuals.dart';
import 'package:fluxer_app/features/profile/presentation/widgets/full_profile/frame.dart';
import 'package:fluxer_app/features/profile/presentation/widgets/user_profile_view.dart';
import 'package:fluxer_app/features/ui/ui.dart';
import 'package:fluxer_app/material_ui.dart';

Future<void> showUserProfileModal(
  BuildContext context, {
  required String userId,
  String? guildId,
  bool autoFocusNote = false,
  Message? message,
}) {
  return pushFluxerDesktopRoute<void>(
    context,
    navigator: Navigator.of(context, rootNavigator: true),
    surface: FluxerDesktopSurface.modal,
    builder: (BuildContext routeContext) => UserProfileModalHost(
      userId: userId,
      guildId: guildId,
      autoFocusNote: autoFocusNote,
      message: message,
    ),
  );
}

class UserProfileModalHost extends ConsumerStatefulWidget {
  const UserProfileModalHost({
    required this.userId,
    this.guildId,
    this.autoFocusNote = false,
    this.message,
    super.key,
  });

  final String userId;
  final String? guildId;
  final bool autoFocusNote;
  final Message? message;

  @override
  ConsumerState<UserProfileModalHost> createState() =>
      _UserProfileModalHostState();
}

class _UserProfileModalHostState extends ConsumerState<UserProfileModalHost> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _openUser(String userId) {
    final NavigatorState navigator = Navigator.of(context)..pop();
    unawaited(
      showUserProfileModal(
        navigator.context,
        userId: userId,
        guildId: widget.guildId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = UserProfileModalFrame.sizeFor(
      MediaQuery.sizeOf(context),
      framed: watchHasFrame(context, ref, widget.userId),
    );
    return Center(
      child: ProfileFrameMargin(
        userId: widget.userId,
        cardWidth: size.width,
        child: SizedBox.fromSize(
          size: size,
          child: Material(
            type: MaterialType.transparency,
            child: UserProfileView(
              modal: true,
              userId: widget.userId,
              guildId: widget.guildId,
              autoFocusNote: widget.autoFocusNote,
              scrollController: _scrollController,
              onCloseRequested: _close,
              onOpenUserProfile: _openUser,
              message: widget.message,
            ),
          ),
        ),
      ),
    );
  }
}
