import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import 'departures_screen.dart';
import 'widgets.dart';

/// Stop search with autocomplete; shows recently viewed stops when empty.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  Timer? _debounce;
  List<Stop> _results = const [];
  bool _searching = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initialQuery.isNotEmpty && _results.isEmpty && !_searching) _search(widget.initialQuery);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () => _search(q));
    setState(() {});
  }

  Future<void> _search(String q) async {
    final gen = ++_generation;
    if (q.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _searching = true);
    final r = await AppScope.of(context).repository.search(q);
    if (mounted && gen == _generation) {
      setState(() {
        _results = r;
        _searching = false;
      });
    }
  }

  void _open(Stop s) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeparturesScreen(stop: s)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    final query = _controller.text.trim();
    return Scaffold(
      appBar: AppBar(
        title: SearchBar(
          controller: _controller,
          autoFocus: widget.initialQuery.isEmpty,
          hintText: 'Search a stop',
          elevation: const WidgetStatePropertyAll(0),
          leading: const Icon(Icons.search),
          trailing: [
            if (query.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  _controller.clear();
                  _onChanged('');
                },
              ),
          ],
          onChanged: _onChanged,
          onSubmitted: _search,
        ),
      ),
      body: query.length < 2
          ? ListenableBuilder(
              listenable: settings,
              builder: (context, _) {
                final recents = settings.recents;
                if (recents.isEmpty) {
                  return const EmptyState(icon: Icons.search, text: 'Type the name of a stop, station or place.');
                }
                return ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
                      child: Row(
                        children: [
                          Expanded(child: Text('Recent', style: Theme.of(context).textTheme.titleSmall)),
                          TextButton(onPressed: settings.clearRecents, child: const Text('Clear')),
                        ],
                      ),
                    ),
                    for (final s in recents)
                      StopTile(stop: s, leading: const Icon(Icons.history), onTap: () => _open(s)),
                  ],
                );
              },
            )
          : Column(
              children: [
                if (_searching) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: _results.isEmpty && !_searching
                      ? const EmptyState(icon: Icons.search_off, text: 'No stops found.')
                      : ListView(
                          children: [for (final s in _results) StopTile(stop: s, onTap: () => _open(s))],
                        ),
                ),
              ],
            ),
    );
  }
}
