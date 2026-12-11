import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Shared action button. The original callback and disabled state are retained.
class SwtorIconButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onPressed;
  final bool onDarkBackground;
  final bool busy;

  const SwtorIconButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.onDarkBackground = false,
    this.busy = false,
  });

  static const _icons = <String, IconData>{
    'Loadout Builder Help': LucideIcons.info,
    'View Totals Notes': LucideIcons.menu,
    'View Percentage Notes': LucideIcons.menu,
    'OK': LucideIcons.check,
    'Close': LucideIcons.x,
    'Done': LucideIcons.check,
    'Cancel': LucideIcons.x,
    'Clear': LucideIcons.trash2,
    'Reset': LucideIcons.rotateCcw,
    'Create': LucideIcons.plus,
    'Save as New Loadout': LucideIcons.filePlus,
    'Overwrite Existing Loadout': LucideIcons.save,
    'Clear Filters': LucideIcons.filterX,
    'Overwrite': LucideIcons.save,
    'New Character': LucideIcons.userPlus,
    'Manage Characters': LucideIcons.users,
    'Save': LucideIcons.save,
    'Edit': LucideIcons.pencil,
    'Duplicate': LucideIcons.copy,
    'Export': LucideIcons.fileDown,
    'Delete': LucideIcons.trash2,
    'Import Loadout': LucideIcons.fileUp,
    'Create Copy': LucideIcons.copy,
    'Create Character': LucideIcons.userPlus,
    'Rename Character': LucideIcons.pencil,
    'Delete Character': LucideIcons.trash2,
    'Import': LucideIcons.fileUp,
    'Yes': LucideIcons.check,
    'Download': LucideIcons.download,
    'Reset Class/Spec': LucideIcons.rotateCcw,
    'Check for Updates': LucideIcons.refreshCw,
    'Clear Gear Selections': LucideIcons.eraser,
    'Save Loadout': LucideIcons.save,
    'Load Loadout': LucideIcons.folderOpen,
    'Clear Loadout': LucideIcons.trash2,
    'Overwrite Selected': LucideIcons.save,
    'Saving...': LucideIcons.save,
  };

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final dark = onDarkBackground || Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? const Color(0xFFD8E7F5) : const Color(0xFF30465C);
    final outline = dark ? const Color(0xFF586675) : const Color(0xFF8293A4);
    return Align(
      alignment: Alignment.center,
      widthFactor: 1,
      heightFactor: 1,
      child: Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 400),
        child: SizedBox.square(
          dimension: 48,
          child: IconButton(
            onPressed: enabled ? onPressed : null,
            iconSize: 32,
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              foregroundColor: foreground,
              disabledForegroundColor: foreground.withValues(alpha: 0.35),
              backgroundColor: Colors.transparent,
              hoverColor: foreground.withValues(alpha: 0.12),
              highlightColor: foreground.withValues(alpha: 0.20),
              side: BorderSide(color: outline.withValues(alpha: enabled ? 1 : 0.35)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              minimumSize: const Size.square(48),
              maximumSize: const Size.square(48),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
            ),
            icon: busy
                ? SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                  )
                : Icon(_icons[tooltip] ?? LucideIcons.helpCircle),
          ),
        ),
      ),
    );
  }
}
