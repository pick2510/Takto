import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import 'adaptive.dart';
import 'departures_screen.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Stop search with autocomplete; shows recently viewed stops when empty.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = '', this.onCancel});

  final String initialQuery;

  /// Leaves the search ("Cancel"): back to the tab the user came from. The
  /// keyboard covers the tab bar, so without it there was no way out.
  final VoidCallback? onCancel;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  final _focus = FocusNode();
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
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  /// Clears the search, closes the keyboard and leaves the tab.
  void _cancel() {
    _debounce?.cancel();
    _controller.clear();
    _focus.unfocus();
    _search('');
    widget.onCancel?.call();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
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
        title: StopSearchField(
          controller: _controller,
          focusNode: _focus,
          autofocus: widget.initialQuery.isEmpty,
          onChanged: _onChanged,
          onSubmitted: _search,
        ),
        actions: [
          if (_focus.hasFocus || query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(onPressed: _cancel, child: Text(t.cancel)),
            ),
        ],
      ),
      body: query.length < 2
          ? ListenableBuilder(
              listenable: settings,
              builder: (context, _) {
                final recents = settings.recents;
                if (recents.isEmpty) {
                  return EmptyState(icon: Icons.search, text: t.searchIntro);
                }
                return ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
                      child: Row(
                        children: [
                          Expanded(child: Text(t.recent, style: Theme.of(context).textTheme.titleSmall)),
                          TextButton(onPressed: settings.clearRecents, child: Text(t.clear)),
                        ],
                      ),
                    ),
                    for (final s in recents)
                      StopTile(
                        stop: s,
                        leading: Icon(pickIcon(context, Icons.history, CupertinoIcons.clock)),
                        onTap: () => _open(s),
                      ),
                  ],
                );
              },
            )
          : Column(
              children: [
                if (_searching) const LoadingHint(),
                Expanded(
                  child: _results.isEmpty && !_searching
                      ? EmptyState(icon: Icons.search_off, text: t.noStopsFound)
                      : ListView(
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          children: [for (final s in _results) StopTile(stop: s, onTap: () => _open(s))],
                        ),
                ),
              ],
            ),
    );
  }
}
