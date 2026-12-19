import 'package:fluxer_app/core/theme/fluxer_theme_extension.dart';
import 'package:fluxer_app/features/cosmetics/presentation/cosmetic_visuals.dart';
import 'package:fluxer_app/material_ui.dart';

/// How a person looks in a list of members.
class NameplatePreviewRow extends StatelessWidget {
  const NameplatePreviewRow({
    required this.userId,
    required this.name,
    required this.avatar,
    super.key,
  });

  final String userId;
  final String name;
  final Widget avatar;

  @override
  Widget build(BuildContext context) {
    return NameplateBackground(
      userId: userId,
      alwaysMoving: true,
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
            avatar,
            const SizedBox(width: 10),
            Expanded(
              child: CosmeticName(
                name,
                userId: userId,
                style: context.textStyles.label.copyWith(
                  color: context.colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
