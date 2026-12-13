import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../data/pack_manager.dart';
import 'adaptive.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final apple = isApple(context);
    return Scaffold(
      // iOS settings: grey background with white rounded groups.
      backgroundColor: apple ? groupedBackground(context) : null,
      appBar: AppBar(title: const Text('Settings'), backgroundColor: apple ? groupedBackground(context) : null),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.settings, scope.packs]),
        builder: (context, _) {
          final s = scope.settings;
          return ListView(
            children: [
              SettingsSection(
                title: 'Offline timetable',
                children: [_PackCard(packs: scope.packs, framed: !apple)],
              ),
              SettingsSection(
                title: 'Real-time data',
                children: [
                  if (kIsWeb)
                    const ListTile(
                      leading: Icon(Icons.phone_iphone),
                      title: Text('Only in the app'),
                      subtitle: Text('The web version shows the timetable. Delays and disruptions need the app.'),
                    )
                  else
                    ListTile(
                      leading: const Icon(Icons.key_outlined),
                      title: const Text('opentransportdata.swiss API key'),
                      subtitle: Text(
                        s.ojpToken.isEmpty
                            ? 'Not set: only the offline timetable is used'
                            : s.hasOwnToken
                            ? 'Your key •••${s.ojpToken.substring(s.ojpToken.length - 4)}'
                            : 'Built-in key',
                      ),
                      trailing: chevron(context),
                      onTap: () => _editToken(context),
                    ),
                ],
              ),
              SettingsSection(
                title: 'Display',
                children: [
                  SwitchListTile.adaptive(
                    secondary: const Icon(Icons.timer_outlined),
                    title: const Text('Show minutes until departure'),
                    subtitle: const Text('Otherwise show clock times'),
                    value: s.relativeTime,
                    onChanged: (v) => s.relativeTime = v,
                  ),
                ],
              ),
              const SettingsSection(
                title: 'About',
                children: [
                  ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Takto'),
                    subtitle: Text(
                      'Departures for Swiss public transport. Timetable and real-time data: opentransportdata.swiss. '
                      'Maps: © OpenStreetMap contributors.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editToken(BuildContext context) async {
    final settings = AppScope.of(context).settings;
    final controller = TextEditingController(text: settings.hasOwnToken ? settings.ojpToken : '');
    final result = await showAppDialog<String>(
      context,
      title: 'API key',
      content: (c) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Create a free key for "OJP 2.0" at api-manager.opentransportdata.swiss and paste it here.'),
          dialogLink(
            c,
            label: 'Open the API manager',
            onPressed: () => launchUrl(Uri.parse('https://api-manager.opentransportdata.swiss/')),
          ),
          dialogTextField(c, controller: controller, label: 'Key', obscure: true),
        ],
      ),
      actions: (c) => [
        dialogAction(c, label: 'Cancel', onPressed: () => Navigator.pop(c)),
        dialogAction(c, label: 'Save', primary: true, onPressed: () => Navigator.pop(c, controller.text)),
      ],
    );
    if (result != null) settings.ojpToken = result;
  }
}

String _date(DateTime d) => '${d.day}.${d.month}.${d.year}';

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
      status = 'Downloading… ${(packs.progress * 100).round()} %';
    } else if (db != null && !packs.canDownload) {
      status = 'All of Switzerland, valid until ${_date(db.feedEnd)}. Read from the server as needed.';
    } else if (db != null) {
      status = expired
          ? 'Expired on ${_date(db.feedEnd)}. Please update.'
          : 'All of Switzerland, valid until ${_date(db.feedEnd)}';
    } else if (packs.usingRemote) {
      status = 'Not downloaded: read from the server as needed. Download it to use Takto without a connection.';
    } else {
      status = 'Not installed. Without it, departures need a connection.';
    }

    final body = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                db != null && !expired ? Icons.offline_pin : Icons.cloud_download_outlined,
                color: expired ? theme.colorScheme.error : theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(status, style: theme.textTheme.bodyLarge)),
            ],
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
                      db == null
                          ? 'Download${avail != null ? ' (${(avail.size / 1e6).round()} MB)' : ''}'
                          : 'Update${avail != null ? ' (${(avail.size / 1e6).round()} MB)' : ''}',
                    ),
                    onPressed: packs.install,
                  ),
                if (db != null && packs.state != PackState.downloading)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                    onPressed: () async {
                      final ok = await showAppDialog<bool>(
                        context,
                        title: 'Delete the offline timetable?',
                        content: (c) => const Text('Departures will then only be shown with a connection.'),
                        actions: (c) => [
                          dialogAction(c, label: 'Cancel', onPressed: () => Navigator.pop(c, false)),
                          dialogAction(
                            c,
                            label: 'Delete',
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
                  TextButton(onPressed: packs.checkForUpdate, child: const Text('Check for update')),
              ],
            ),
          ],
        ],
      ),
    );
    return framed ? Card.outlined(margin: const EdgeInsets.symmetric(horizontal: 12), child: body) : body;
  }
}
