import 'package:flutter/material.dart';

/// A supplied offline fixture, not an account finder or delivery service.
class AddressedPreview extends ChangeNotifier {
  AddressedPreview({
    required this.viewerId,
    required Map<String, String> knownAccounts,
    required Iterable<AddressedExample> examples,
  })  : _knownAccounts = Map.unmodifiable(knownAccounts),
        _examples = List.unmodifiable(examples);

  final String viewerId;
  final Map<String, String> _knownAccounts;
  final List<AddressedExample> _examples;
  final _arrivals = <String, AddressedExample>{};
  final _unreadIds = <String>{};
  bool _muted = false;
  int _notificationPreviews = 0;

  bool get muted => _muted;
  bool get hasUnread => _unreadIds.isNotEmpty;
  bool isFixtureUnread(String? receiptId) => _unreadIds.contains(receiptId);
  int get notificationPreviews => _notificationPreviews;

  void setMuted(bool value) {
    if (_muted == value) return;
    _muted = value;
    notifyListeners();
  }

  /// Offline event injection only. Stable receipt IDs are scoped to this
  /// fixture, not generated from account names, bodies, or device clocks.
  bool receiveFixture(String receiptId, AddressedExample example) {
    if (receiptId.isEmpty ||
        _arrivals.containsKey(receiptId) ||
        example.recipientId != viewerId ||
        example.senderId == viewerId) {
      return false;
    }
    _arrivals[receiptId] = example;
    _unreadIds.add(receiptId);
    if (!_muted) _notificationPreviews++;
    notifyListeners();
    return true;
  }

  void markFixtureRead(String? receiptId) {
    if (_unreadIds.remove(receiptId)) notifyListeners();
  }

  String? displayForExactId(String id) => _knownAccounts[id];

  Iterable<MapEntry<String?, AddressedExample>> get visibleExamples sync* {
    yield* _arrivals.entries.toList().reversed;
    for (final example in _examples) {
      if (example.senderId == viewerId || example.recipientId == viewerId) {
        yield MapEntry(null, example);
      }
    }
  }
}

class AddressedExample {
  const AddressedExample(this.senderId, this.recipientId, this.body);
  final String senderId;
  final String recipientId;
  final String body;
}

/// One opening from Chats, shared by the inbox and any child route.
class AddressedPreviewOpening extends ChangeNotifier {
  bool _active = true;

  bool get active => _active;

  void retire() {
    if (!_active) return;
    _active = false;
    // Chats can change its fixture during a build while a sibling overlay
    // owns the visible route. Block old callbacks now, rebuild after layout.
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  Widget guard(Widget child) => AnimatedBuilder(
        animation: this,
        builder: (_, content) => _active
            ? content!
            : Scaffold(
                appBar: AppBar(title: const Text('@你我他')),
                body: const Center(child: Text('消息预览已切换，请从地微重新打开。')),
              ),
        child: child,
      );
}

class AddressedPreviewPage extends StatefulWidget {
  const AddressedPreviewPage({
    super.key,
    required this.preview,
    this.opening,
  });
  final AddressedPreview preview;
  final AddressedPreviewOpening? opening;

  @override
  State<AddressedPreviewPage> createState() => _AddressedPreviewPageState();
}

class _AddressedPreviewPageState extends State<AddressedPreviewPage> {
  final _account = TextEditingController();
  String? _checkedId;

  AddressedPreviewOpening _localOpening = AddressedPreviewOpening();
  AddressedPreviewOpening get _opening => widget.opening ?? _localOpening;

  @override
  void didUpdateWidget(covariant AddressedPreviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.preview, widget.preview) ||
        !identical(oldWidget.opening, widget.opening)) {
      _localOpening.retire();
      _localOpening = AddressedPreviewOpening();
      _checkedId = null;
      _account.clear();
    }
  }

  @override
  void dispose() {
    _localOpening.retire();
    _account.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final opening = _opening;
    bool isCurrent() =>
        mounted && identical(preview, widget.preview) && opening.active;
    final checkedId = _checkedId;
    final name =
        checkedId == null ? null : preview.displayForExactId(checkedId);
    return AnimatedBuilder(
        animation: preview,
        builder: (context, _) => Scaffold(
              appBar: AppBar(
                title: const Text('@你我他'),
                actions: [
                  IconButton(
                    key: const Key('addressed-settings'),
                    tooltip: '消息设置',
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () {
                      if (!isCurrent()) return;
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => opening.guard(
                          AddressedSettingsPage(
                            preview: preview,
                            opening: opening,
                          ),
                        ),
                      ));
                    },
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text('离线预览，不会发送消息'),
                  TextField(
                    key: const Key('addressed-account-id'),
                    controller: _account,
                    onChanged: (_) => setState(() => _checkedId = null),
                    decoration: const InputDecoration(labelText: '已知账号 ID'),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      if (isCurrent())
                        setState(() => _checkedId = _account.text);
                    },
                    child: const Text('核对账号'),
                  ),
                  if (checkedId != null)
                    Text(name == null ? '未找到这个确切账号' : '$name（$checkedId）'),
                  const Divider(),
                  const Text('离线消息样例'),
                  for (final entry in preview.visibleExamples)
                    ListTile(
                      key: entry.key == null
                          ? null
                          : ValueKey('addressed-receipt:${entry.key}'),
                      trailing: preview.isFixtureUnread(entry.key)
                          ? Text(
                              '未读',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error),
                            )
                          : null,
                      title: Text(entry.value.senderId == preview.viewerId
                          ? '发出'
                          : '收到'),
                      subtitle: Text(entry.value.body),
                      onTap: () {
                        if (!isCurrent()) return;
                        preview.markFixtureRead(entry.key);
                        if (!isCurrent()) return;
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => opening.guard(Scaffold(
                            appBar: AppBar(title: const Text('@ 消息详情')),
                            body: Column(
                              children: [
                                Text('发件账号：${entry.value.senderId}'),
                                Text('收件账号：${entry.value.recipientId}'),
                                Text(entry.value.body),
                              ],
                            ),
                          )),
                        ));
                      },
                    ),
                ],
              ),
            ));
  }
}

class AddressedSettingsPage extends StatelessWidget {
  const AddressedSettingsPage({
    super.key,
    required this.preview,
    this.opening,
  });
  final AddressedPreview preview;
  final AddressedPreviewOpening? opening;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: preview,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('@ 消息设置')),
          body: ListView(children: [
            SwitchListTile(
              key: const Key('addressed-mute'),
              title: const Text('消息免打扰'),
              subtitle: const Text('仍可收到消息；静音时只显示新消息红点。'),
              value: preview.muted,
              onChanged: (value) {
                if (opening?.active ?? true) preview.setMuted(value);
              },
            ),
          ]),
        ),
      );
}
