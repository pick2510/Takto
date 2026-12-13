import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../data/pack_manager.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([scope.settings, scope.packs]),
        builder: (context, _) {
          final s = scope.settings;
          return ListView(
            children: [
              const _Header('Offline timetable'),
              _PackCard(packs: scope.packs),
              const _Header('Real-time data'),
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
                  onTap: () => _editToken(context),
                ),
              const _Header('Display'),
              SwitchListTile(
                secondary: const Icon(Icons.timer_outlined),
                title: const Text('Show minutes until departure'),
                subtitle: const Text('Otherwise show clock times'),
                value: s.relativeTime,
                onChanged: (v) => s.relativeTime = v,
              ),
              const _Header('About'),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Wemlin Reloaded'),
                subtitle: Text(
                  'A new take on Wemlin. Timetable and real-time data: opentransportdata.swiss. '
                  'Maps: © OpenStreetMap contributors.',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editToken(BuildContext context) async {
    final settings = AppScope.of(context).settings;
    final controller = TextEditingController(text: settings.hasOwnToken ? settings.ojpToken : '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('API key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create a free key for "OJP 2.0" at api-manager.opentransportdata.swiss and paste it here.'),
            TextButton(
              onPressed: () => launchUrl(Uri.parse('https://api-manager.opentransportdata.swiss/')),
              child: const Text('Open the API manager'),
            ),
            TextField(
              controller: controller,
              obscureText: true,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Key', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (result != null) settings.ojpToken = result;
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

String _date(DateTime d) => '${d.day}.${d.month}.${d.year}';

class _PackCard extends StatelessWidget {
  const _PackCard({required this.packs});

  final PackManager packs;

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
      status = 'Not downloaded: read from the server as needed. Download it to use Wemlin without a connection.';
    } else {
      status = 'Not installed. Without it, departures need a connection.';
    }

    return Card.outlined(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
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
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('Delete the offline timetable?'),
                            content: const Text('Departures will then only be shown with a connection.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                            ],
                          ),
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
      ),
    );
  }
}
