import 'package:material_ui/material_ui.dart';
import 'package:ohana/data/local/app_database.dart';

class AppSyncStatusPill extends StatelessWidget {
  const AppSyncStatusPill({
    required this.database,
    this.onTap,
    this.horizontalPadding = 8,
    this.verticalPadding = 6,
    this.iconGap = 4,
    this.fontSize = 12,
    this.iconSize = 15,
    this.borderOpacity = 0.2,
    super.key,
  });

  final AppDatabase database;
  final VoidCallback? onTap;
  final double horizontalPadding;
  final double verticalPadding;
  final double iconGap;
  final double fontSize;
  final double iconSize;
  final double borderOpacity;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SyncOutboxData>>(
      stream: (database.select(
        database.syncOutbox,
      )..where((record) => record.syncedAt.isNull())).watch(),
      builder: (context, snapshot) {
        final pending = snapshot.data ?? const <SyncOutboxData>[];
        final hasConflict = pending.any(
          (record) =>
              record.lastError?.startsWith('Product edit conflict:') ?? false,
        );
        final hasError = pending.any((record) => record.lastError != null);
        final label = snapshot.hasError
            ? 'Sync status unavailable'
            : !snapshot.hasData
            ? 'Checking sync'
            : pending.isEmpty
            ? 'Synced'
            : hasConflict
            ? 'Product conflict'
            : hasError
            ? 'Sync needs attention'
            : '${pending.length} waiting to sync';
        final icon = snapshot.hasError
            ? Icons.error_outline
            : pending.isEmpty
            ? Icons.check_circle
            : hasConflict
            ? Icons.warning_amber
            : hasError
            ? Icons.error_outline
            : Icons.sync;
        final iconColor =
            snapshot.hasData && pending.isEmpty && !snapshot.hasError
            ? const Color(0xFF12A876)
            : const Color(0xFFFF9F1C);
        return Semantics(
          button: onTap != null,
          label: 'Synchronization status: $label',
          child: Material(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(30),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(30),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: verticalPadding,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: borderOpacity),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: iconSize, color: iconColor),
                    SizedBox(width: iconGap),
                    Text(
                      label,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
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
