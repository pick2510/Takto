import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../data/stop_timetable.dart';
import '../l10n/l10n.dart';
import 'adaptive.dart';
import 'desktop.dart';
import 'glass.dart';
import 'timetable_pdf.dart';
import 'widgets.dart';

/// What the PDF screen asks of the system; replaced in tests.
class PdfSystem {
  const PdfSystem();

  /// The first page as a picture, sharp enough to zoom in.
  Future<ui.Image> render(Uint8List pdf) async => (await Printing.raster(pdf, pages: [0], dpi: 220).first).toImage();

  /// The share sheet ([from]: the button it points at on an iPad); a download in the browser.
  Future<void> share(Uint8List pdf, String name, Rect? from) =>
      Printing.sharePdf(bytes: pdf, filename: name, bounds: from);

  Future<void> print(Uint8List pdf, String name) => Printing.layoutPdf(onLayout: (_) => pdf, name: name);
}

PdfSystem pdfSystem = const PdfSystem();

/// Shows a line's timetable page, to zoom into, and to share or print from the bar.
class PdfScreen extends StatefulWidget {
  const PdfScreen({super.key, required this.pdf, required this.timetable});

  final Uint8List pdf;
  final StopTimetable timetable;

  @override
  State<PdfScreen> createState() => _PdfScreenState();
}

class _PdfScreenState extends State<PdfScreen> {
  final _shareKey = GlobalKey();
  ui.Image? _page;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _render();
  }

  Future<void> _render() async {
    try {
      final page = await pdfSystem.render(widget.pdf);
      if (!mounted) return page.dispose();
      setState(() => _page = page);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _page?.dispose();
    super.dispose();
  }

  Future<void> _try(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _share() {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    final from = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    _try(() => pdfSystem.share(widget.pdf, timetableFileName(widget.timetable), from));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.timetable.direction;
    final page = _page;
    return Scaffold(
      appBar: AppBar(
        leading: glassBackButton(context),
        leadingWidth: glassLeadingWidth(context),
        titleSpacing: isApple(context) ? 0 : null,
        titleTextStyle: pushedTitleStyle(context),
        title: Row(
          children: [
            LineBadge(line: d.line, mode: d.mode, operator: d.operator, at: d.stop, compact: true),
            const SizedBox(width: 10),
            Expanded(child: Text(widget.timetable.destination, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          // The iOS share sheet has "Print" itself.
          if (!isApple(context) || kIsWeb)
            BarButton(
              tooltip: t.printPdf,
              icon: Icons.print_outlined,
              appleIcon: CupertinoIcons.printer,
              onPressed: () => _try(() => pdfSystem.print(widget.pdf, timetableFileName(widget.timetable))),
            ),
          BarButton(
            key: _shareKey,
            // Linux and Windows have no share sheet: the page opens in the PDF viewer, to save it there.
            tooltip: kIsWeb
                ? t.downloadPdf
                : opensPdf
                ? t.openPdf
                : t.sharePdf,
            icon: kIsWeb
                ? Icons.download
                : opensPdf
                ? Icons.open_in_new
                : Icons.share,
            appleIcon: kIsWeb ? CupertinoIcons.arrow_down_to_line : CupertinoIcons.share,
            onPressed: _share,
          ),
          const BarEdge(),
        ],
      ),
      body: _error != null
          // Sharing still works without the preview.
          ? EmptyState(icon: Icons.picture_as_pdf_outlined, text: t.noPdfPreview)
          : page == null
          ? const Center(child: CircularProgressIndicator.adaptive())
          : InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: AspectRatio(
                    aspectRatio: page.width / page.height,
                    child: DecoratedBox(
                      // Paper stays white in dark mode too.
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        boxShadow: [BoxShadow(blurRadius: 8, color: Colors.black26)],
                      ),
                      child: Semantics(
                        image: true,
                        label: '${d.stop.name}, ${d.line}, ${t.towards(widget.timetable.destination)}',
                        child: RawImage(image: page, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
