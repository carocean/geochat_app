import 'package:flutter/material.dart';

enum XShareOrigin { geoChat, x }

/// An immutable entry from the injected, local fixture; not a platform post.
class XShareExample {
  final XShareOrigin origin;
  final String title;
  final String summary;
  final bool publicExample;

  const XShareExample({
    required this.origin,
    required this.title,
    required this.summary,
    this.publicExample = false,
  });
}

/// No service client, sender, or persistence. The production portal omits it.
class XSharePreview {
  final List<XShareExample> examples;

  XSharePreview(Iterable<XShareExample> examples)
      : examples = List.unmodifiable(examples);
}

class XSharePreviewPage extends StatefulWidget {
  final XSharePreview preview;

  const XSharePreviewPage({super.key, required this.preview});

  @override
  State<XSharePreviewPage> createState() => _XSharePreviewPageState();
}

class _XSharePreviewPageState extends State<XSharePreviewPage> {
  XShareOrigin _origin = XShareOrigin.geoChat;
  XShareExample? _selected;
  int _selectionRound = 0;

  void _retireSelection() {
    _selectionRound++;
    _selected = null;
  }

  @override
  void didUpdateWidget(covariant XSharePreviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.preview, widget.preview)) _retireSelection();
  }

  void _chooseOrigin(XShareOrigin origin) {
    if (_origin == origin) return;
    setState(() {
      _origin = origin;
      _retireSelection();
    });
  }

  @override
  Widget build(BuildContext context) {
    final examples = widget.preview.examples.where(
      (entry) => entry.origin == _origin && entry.publicExample,
    );
    final selected = _selected;
    final round = _selectionRound;
    return Scaffold(
      appBar: AppBar(title: const Text('X 分享预览')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('离线示例，不发送、不导入。'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('地微 → X'),
                selected: _origin == XShareOrigin.geoChat,
                onSelected: (_) => _chooseOrigin(XShareOrigin.geoChat),
              ),
              ChoiceChip(
                label: const Text('X → 地微'),
                selected: _origin == XShareOrigin.x,
                onSelected: (_) => _chooseOrigin(XShareOrigin.x),
              ),
            ],
          ),
          if (examples.isEmpty) const Text('此方向没有公开示例。'),
          for (final entry in examples)
            ListTile(
              title: Text(entry.title),
              selected: identical(selected, entry),
              onTap: () {
                // A delayed tap belongs to the direction and snapshot that
                // produced it, even if the user later returns to that direction.
                if (!mounted || round != _selectionRound) return;
                setState(() => _selected = entry);
              },
            ),
          if (selected != null)
            Card(
              child: ListTile(
                title: const Text('拟分享内容'),
                subtitle: Text(selected.summary),
              ),
            ),
        ],
      ),
    );
  }
}
