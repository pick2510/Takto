import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../data/pack_manager.dart';
import 'adaptive.dart';
import 'glass.dart';
import '../l10n/l10n.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final apple = isApple(context);
    return Scaffold(
      // iOS settings: grey background with white rounded groups.
      backgroundColor: apple ? groupedBackground(context) : null,
      extendBodyBehindAppBar: extendBehindBar(context),
      appBar: AppBar(title: Text(t.tabSettings)),
      body: ScrollEdge(
        bottom: true,
        child: ListenableBuilder(
          listenable: Listenable.merge([scope.settings, scope.packs]),
          builder: (context, _) {
            final s = scope.settings;
            return ListView(
              children: [
                SettingsSection(
                  title: t.sectionOffline,
                  children: [_PackCard(packs: scope.packs, framed: !apple)],
                ),
                SettingsSection(
                  title: t.sectionRealtime,
                  children: [
                    if (kIsWeb && s.liveSource != null)
                      ListTile(
                        leading: settingsIcon(
                          context,
                          Icons.cloud_outlined,
                          CupertinoIcons.cloud_fill,
                          CupertinoColors.systemBlue,
                        ),
                        title: Text(t.liveFromServer),
                      )
                    else if (kIsWeb)
                      ListTile(
                        leading: settingsIcon(
                          context,
                          Icons.phone_iphone,
                          CupertinoIcons.device_phone_portrait,
                          CupertinoColors.systemGrey,
                        ),
                        title: Text(t.onlyInApp),
                        subtitle: Text(t.webRealtimeHint),
                      )
                    else
                      ListTile(
                        leading: settingsIcon(
                          context,
                          Icons.key_outlined,
                          CupertinoIcons.lock_fill,
                          CupertinoColors.systemGrey,
                        ),
                        title: Text(t.apiKeySetting),
                        subtitle: Text(
                          s.hasOwnToken
                              ? t.yourKey(s.ojpToken.substring(s.ojpToken.length - 4))
                              : s.liveSource == null
                              ? t.keyNotSet
                              : s.liveSource!.endpoint != null
                              ? t.liveViaServer
                              : t.builtInKey,
                        ),
                        trailing: chevron(context),
                        onTap: () => _editToken(context),
                      ),
                  ],
                ),
                SettingsSection(
                  title: t.sectionDisplay,
                  children: [
                    SwitchListTile.adaptive(
                      secondary: settingsIcon(
                        context,
                        Icons.timer_outlined,
                        CupertinoIcons.timer,
                        CupertinoColors.systemOrange,
                      ),
                      title: Text(t.showMinutesSetting),
                      subtitle: Text(t.otherwiseClock),
                      value: s.relativeTime,
                      onChanged: (v) => s.relativeTime = v,
                    ),
                    // Only the iPhone has the glass.
                    if (apple && glassDrawn) GlassLookTile(value: s.glassLook, onChanged: (v) => s.glassLook = v),
                  ],
                ),
                SettingsSection(
                  title: t.sectionAbout,
                  children: [
                    ListTile(
                      leading: settingsIcon(
                        context,
                        Icons.info_outline,
                        CupertinoIcons.info,
                        CupertinoColors.systemBlue,
                      ),
                      title: const Text('Takto'),
                      subtitle: Text(t.aboutText),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _editToken(BuildContext context) async {
    final settings = AppScope.of(context).settings;
    final controller = TextEditingController(text: settings.hasOwnToken ? settings.ojpToken : '');
    final result = await showAppDialog<String>(
      context,
      title: t.apiKey,
      content: (c) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.apiKeyHelp),
          dialogLink(
            c,
            label: t.openApiManager,
            onPressed: () => launchUrl(Uri.parse('https://api-manager.opentransportdata.swiss/')),
          ),
          dialogTextField(c, controller: controller, label: t.keyLabel, obscure: true),
        ],
      ),
      actions: (c) => [
        dialogAction(c, label: t.cancel, onPressed: () => Navigator.pop(c)),
        dialogAction(c, label: t.save, primary: true, onPressed: () => Navigator.pop(c, controller.text)),
      ],
    );
    if (result != null) settings.ojpToken = result;
  }
}

String _date(DateTime d) => DateFormat.yMd(t.localeName).format(d);

class _PackCard extends StatelessWidget {
  const _PackCard({required this.packs, this.framed = true});

  final PackManager packs;

  /// In a card (Material); inside the iOS group the group is the frame.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final db = packs.db;
    final avail = packs.available;
    final now = DateTime.now();
    final expired = db != null && !db.covers(now);
    final String status;
    if (packs.state == PackState.downloading) {
      status = t.downloading((packs.progress * 100).round());
    } else if (db != null && !packs.canDownload) {
      status = t.packRemote(_date(db.feedEnd));
    } else if (db != null) {
      status = expired ? t.packExpired(_date(db.feedEnd)) : t.packValid(_date(db.feedEnd));
    } else if (packs.usingRemote) {
      status = t.packNotDownloaded;
    } else {
      status = t.packNotInstalled;
    }

    final body = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                db != null && !expired
                    ? pickIcon(context, Icons.offline_pin, CupertinoIcons.checkmark_seal_fill)
                    : pickIcon(context, Icons.cloud_download_outlined, CupertinoIcons.cloud_download),
                color: expired ? theme.colorScheme.error : theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(status, style: theme.textTheme.bodyLarge)),
            ],
          ),
          // The end date stays the same all year; this one shows that the daily updates arrive.
          if (db != null && packs.state != PackState.downloading)
            if (DateTime.tryParse(db.created) case final created?)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 2),
                child: Text(
                  t.packAsOf(DateFormat.yMd(t.localeName).add_Hm().format(created.toLocal())),
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
          if (packs.state == PackState.downloading) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: packs.progress),
          ],
          if (packs.error != null) ...[
            const SizedBox(height: 8),
            Text(
              packs.error!,
              // A failed update check is harmless while a valid timetable is installed.
              style: TextStyle(color: db != null && !expired ? theme.colorScheme.outline : theme.colorScheme.error),
            ),
          ],
          if (packs.canDownload) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if (packs.state != PackState.downloading && (db == null || packs.updateAvailable || expired))
                  FilledButton.icon(
                    icon: const Icon(Icons.download),
                    label: Text(
                      avail == null
                          ? (db == null ? t.download : t.update)
                          : t.withSize(db == null ? t.download : t.update, (avail.size / 1e6).round()),
                    ),
                    onPressed: packs.install,
                  ),
                if (db != null && packs.state != PackState.downloading)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: Text(t.delete),
                    onPressed: () async {
                      final ok = await showAppDialog<bool>(
                        context,
                        title: t.deleteTimetableQ,
                        content: (c) => Text(t.deleteTimetableBody),
                        actions: (c) => [
                          dialogAction(c, label: t.cancel, onPressed: () => Navigator.pop(c, false)),
                          dialogAction(
                            c,
                            label: t.delete,
                            primary: true,
                            destructive: true,
                            onPressed: () => Navigator.pop(c, true),
                          ),
                        ],
                      );
                      if (ok == true) packs.remove();
                    },
                  ),
                if (db != null && packs.state != PackState.downloading)
                  TextButton(onPressed: packs.checkForUpdate, child: Text(t.checkForUpdate)),
              ],
            ),
          ],
        ],
      ),
    );
    return framed ? Card.outlined(margin: const EdgeInsets.symmetric(horizontal: 12), child: body) : body;
  }
}
