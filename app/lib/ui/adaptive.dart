import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoActionSheet,
        CupertinoActionSheetAction,
        CupertinoActivityIndicator,
        CupertinoAlertDialog,
        CupertinoButton,
        CupertinoColors,
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        showCupertinoModalPopup,
        CupertinoDialogAction,
        CupertinoListSection,
        CupertinoListTileChevron,
        CupertinoSearchTextField,
        CupertinoTextField;
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';

export 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons, CupertinoColors, CupertinoSlidingSegmentedControl;

/// iPhone (and iPad, Mac): the controls look like iOS. Android and the web on
/// other systems keep Material.
bool isApple(BuildContext context) {
  final p = Theme.of(context).platform;
  return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
}

/// [apple] on Apple platforms (SF-style Cupertino icons), [material] elsewhere.
IconData pickIcon(BuildContext context, IconData material, IconData apple) => isApple(context) ? apple : material;

/// The icon in front of a settings row: on iOS a white symbol on a coloured
/// rounded square, as in the Settings app; elsewhere the plain Material icon.
Widget settingsIcon(BuildContext context, IconData material, IconData apple, Color color) {
  if (!isApple(context)) return Icon(material);
  return Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
    child: Icon(apple, color: Colors.white, size: 19),
  );
}

/// A slim "loading" hint above a list: a bar on Android, the iOS spinner on Apple.
class LoadingHint extends StatelessWidget {
  const LoadingHint({super.key});

  @override
  Widget build(BuildContext context) => isApple(context)
      ? const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: CupertinoActivityIndicator())
      : const LinearProgressIndicator(minHeight: 2);
}

/// The iOS chevron at the end of a row that opens another screen; nothing on Android.
Widget? chevron(BuildContext context) => isApple(context) ? const CupertinoListTileChevron() : null;

/// A group of settings: inset rounded group (iOS) or a coloured header (Material).
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (isApple(context)) {
      return CupertinoListSection.insetGrouped(
        // Small grey capitals above the group, as in the Settings app.
        header: Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
          ),
        ),
        backgroundColor: Colors.transparent,
        decoration: BoxDecoration(color: groupColor(context), borderRadius: BorderRadius.circular(10)),
        // Material list tiles inside need a Material to paint their highlight on.
        children: [for (final c in children) Material(type: MaterialType.transparency, child: c)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(title, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
        ),
        ...children,
      ],
    );
  }
}

/// Lets the user pick one of [options]: an action sheet on iOS, a bottom sheet elsewhere. Null when dismissed.
Future<T?> pickOne<T>(BuildContext context, {required String title, required Map<T, String> options}) {
  if (isApple(context)) {
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title),
        actions: [
          for (final MapEntry(:key, :value) in options.entries)
            CupertinoActionSheetAction(onPressed: () => Navigator.pop(context, key), child: Text(value)),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final MapEntry(:key, :value) in options.entries)
            ListTile(title: Text(value), onTap: () => Navigator.pop(context, key)),
        ],
      ),
    ),
  );
}

/// A dialog button: iOS dialog action or Material text / filled button.
Widget dialogAction(
  BuildContext context, {
  required String label,
  required VoidCallback onPressed,
  bool primary = false,
  bool destructive = false,
}) {
  if (isApple(context)) {
    return CupertinoDialogAction(
      onPressed: onPressed,
      isDefaultAction: primary,
      isDestructiveAction: destructive,
      child: Text(label),
    );
  }
  return primary
      ? FilledButton(onPressed: onPressed, child: Text(label))
      : TextButton(onPressed: onPressed, child: Text(label));
}

/// A text link inside a dialog.
Widget dialogLink(BuildContext context, {required String label, required VoidCallback onPressed}) => isApple(context)
    ? CupertinoButton(padding: const EdgeInsets.symmetric(vertical: 8), onPressed: onPressed, child: Text(label))
    : TextButton(onPressed: onPressed, child: Text(label));

/// A text field inside a dialog. The iOS alert has no Material underneath.
Widget dialogTextField(
  BuildContext context, {
  required TextEditingController controller,
  required String label,
  bool obscure = false,
}) => isApple(context)
    ? CupertinoTextField(controller: controller, placeholder: label, obscureText: obscure, autocorrect: false)
    : TextField(
        controller: controller,
        obscureText: obscure,
        autocorrect: false,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      );

/// The iOS alert on Apple, a Material dialog elsewhere.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext) content,
  required List<Widget> Function(BuildContext) actions,
}) => showAdaptiveDialog<T>(
  context: context,
  builder: (c) => isApple(c)
      ? CupertinoAlertDialog(
          title: Text(title),
          content: Padding(padding: const EdgeInsets.only(top: 8), child: content(c)),
          actions: actions(c),
        )
      : AlertDialog(title: Text(title), content: content(c), actions: actions(c)),
);

/// The search field: iOS search field (with its own clear button) or a Material search bar.
class StopSearchField extends StatelessWidget {
  const StopSearchField({
    super.key,
    required this.controller,
    required this.autofocus,
    required this.onChanged,
    required this.onSubmitted,
    this.focusNode,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    if (isApple(context)) {
      return CupertinoSearchTextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        placeholder: t.searchHint,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onSuffixTap: () {
          controller.clear();
          onChanged('');
        },
      );
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SearchBar(
        controller: controller,
        focusNode: focusNode,
        autoFocus: autofocus,
        hintText: t.searchHint,
        elevation: const WidgetStatePropertyAll(0),
        leading: const Icon(Icons.search),
        trailing: [
          if (controller.text.trim().isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: t.clear,
              onPressed: () {
                controller.clear();
                onChanged('');
              },
            ),
        ],
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      ),
    );
  }
}

/// Grey of iOS grouped screens (Settings), adapted to light and dark.
Color groupedBackground(BuildContext context) => CupertinoColors.systemGroupedBackground.resolveFrom(context);

/// White (dark grey in dark mode) of a group on that grey.
Color groupColor(BuildContext context) => CupertinoColors.secondarySystemGroupedBackground.resolveFrom(context);

/// Lets the user pick a date and time, from yesterday up to a year ahead: the
/// iOS wheel in a sheet on Apple platforms, the calendar and the clock dialog
/// elsewhere. Null when cancelled.
Future<DateTime?> pickDateTime(BuildContext context, {required DateTime initial, required DateTime now}) async {
  final first = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
  final last = now.add(const Duration(days: 365));
  var start = DateTime(initial.year, initial.month, initial.day, initial.hour, initial.minute);
  if (start.isBefore(first)) start = first;
  if (start.isAfter(last)) start = last;
  if (isApple(context)) {
    var picked = start;
    final ok = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (c) {
        final cs = Theme.of(c).colorScheme;
        return Container(
          height: 320,
          color: cs.surfaceContainerLow,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Row(
                  children: [
                    CupertinoButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
                    const Spacer(),
                    CupertinoButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(t.done, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                Expanded(
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.dateAndTime,
                    use24hFormat: true,
                    initialDateTime: start,
                    minimumDate: first,
                    maximumDate: last,
                    onDateTimeChanged: (v) => picked = v,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return ok == true ? picked : null;
  }
  final day = await showDatePicker(context: context, initialDate: start, firstDate: first, lastDate: last);
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(start),
    builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  if (time == null) return null;
  return DateTime(day.year, day.month, day.day, time.hour, time.minute);
}
