import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Optional in-process host binding. The shipped app registers no service.
const summonPreviewService = 'geochat.summon.preview.v1';

class SummonLease {
  final String owner;
  final String scene;
  final String session;
  final int generation;
  final Duration validFor;
  final Stopwatch _age = Stopwatch()..start();

  SummonLease({
    required this.owner,
    required this.scene,
    required this.session,
    required this.generation,
    required this.validFor,
  });

  Duration get remaining => validFor - _age.elapsed;
}

/// Supplies the already generated, blank Summon program. No capture, request
/// transcript, save, network transport, or permission delegation in this API.
class SummonPreviewHost {
  final ValueListenable<SummonLease?> current;
  final Future<String> Function(SummonLease) read;
  int _highestUsed = 0;

  SummonPreviewHost({required this.current, required this.read});

  bool eligible(SummonLease lease, String owner, String scene) =>
      identical(current.value, lease) &&
      owner.isNotEmpty &&
      owner == lease.owner &&
      scene == lease.scene &&
      lease.session.isNotEmpty &&
      lease.generation > _highestUsed &&
      lease.remaining > Duration.zero &&
      lease.validFor <= const Duration(seconds: 30);

  Future<String> take(SummonLease lease, String owner, String scene) {
    if (!eligible(lease, owner, scene)) {
      return Future<String>.error(const FormatException('stale preview'));
    }
    _highestUsed = lease.generation;
    return read(lease);
  }
}

typedef _Json = Map<String, dynamic>;

class SummonPreview {
  final String title;
  final Map<String, bool> _requiredById;
  final Map<String, String> _labelsById;
  const SummonPreview._(this.title, this._labelsById, this._requiredById);

  Iterable<String> get fieldLabels => _labelsById.values;

  static bool _keys(Object? raw, List<String> keys) =>
      raw is _Json && raw.length == keys.length && keys.every(raw.containsKey);

  static bool _label(Object? s, int max) =>
      s is String &&
      s.trim().isNotEmpty &&
      s.runes.length <= max &&
      !s.runes.any((c) => c < 32 || c == 127 || (c >= 0xd800 && c <= 0xdfff));

  static Never _invalid() => throw const FormatException('invalid preview');

  static Object? _sorted(Object? value) {
    if (value is _Json) {
      return {
        for (final key in value.keys.toList()..sort()) key: _sorted(value[key]),
      };
    }
    if (value is List) return value.map(_sorted).toList();
    return value;
  }

  factory SummonPreview.parse(String raw, SummonLease lease) {
    if (raw.length > 24000 || utf8.encode(raw).length > 24000) _invalid();
    final data = jsonDecode(raw);
    if (!_keys(data, [
      'schema',
      'owner',
      'scene',
      'session',
      'generation',
      'program',
      'draft'
    ])) {
      _invalid();
    }
    if (data['schema'] != 'geochat.summon-preview.v1' ||
        data['owner'] != lease.owner ||
        data['scene'] != lease.scene ||
        data['session'] != lease.session ||
        data['generation'] is! int ||
        data['generation'] != lease.generation) _invalid();
    final p = data['program'];
    if (!_keys(p, [
      'schema',
      'revision',
      'parentDigest',
      'declaration',
      'programDigest',
      'authorityGranted',
      'semanticsVerified'
    ])) _invalid();
    if (p['schema'] != 'compiled-interaction.v1' ||
        p['revision'] is! int ||
        p['revision'] != 1 ||
        p['parentDigest'] != null ||
        p['authorityGranted'] != false ||
        p['semanticsVerified'] != false) _invalid();
    final d = p['declaration'];
    if (!_keys(d, ['schema', 'title', 'fields', 'save']) ||
        d['schema'] != 'temporary-interaction.v1' ||
        !_label(d['title'], 120) ||
        !_keys(d['save'], ['primitive']) ||
        d['save']['primitive'] != 'local-draft.save') _invalid();
    final fields = d['fields'];
    if (fields is! List || fields.isEmpty || fields.length > 16) _invalid();
    final labels = <String, String>{};
    final requiredById = <String, bool>{};
    final ids = <String>{};
    for (final f in fields) {
      if (!_keys(f, ['id', 'label', 'type', 'required', 'maxLength']) ||
          !_label(f['label'], 80) ||
          f['id'] is! String ||
          !RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,31}$').hasMatch(f['id']) ||
          ['constructor', 'prototype'].contains(f['id']) ||
          !ids.add(f['id']) ||
          f['required'] is! bool ||
          !['text', 'multiline'].contains(f['type']) ||
          f['maxLength'] is! int ||
          f['maxLength'] < 1 ||
          f['maxLength'] > (f['type'] == 'text' ? 2000 : 4000)) _invalid();
      labels[f['id'] as String] = f['label'] as String;
      requiredById[f['id'] as String] = f['required'] as bool;
    }
    // Same bounded C1 record as Summon v0.2.0: ASCII map keys, scalar labels,
    // sorted objects and fixed version. The digest checks consistency only.
    final core = {
      'schema': p['schema'],
      'revision': p['revision'],
      'parentDigest': p['parentDigest'],
      'declaration': d,
    };
    final canonical = jsonEncode(_sorted(core));
    final expected =
        'sha256:${sha256.convert(utf8.encode('cj.summon.c1\u0000interaction-program\u0000$canonical'))}';
    final draft = data['draft'];
    if (p['programDigest'] != expected ||
        !_keys(draft, ['schema', 'programDigest', 'revision', 'values']) ||
        draft['schema'] != 'interaction-draft.v1' ||
        draft['programDigest'] != expected ||
        draft['revision'] is! int ||
        draft['revision'] != 0 ||
        !_keys(draft['values'], ids.toList()) ||
        (draft['values'] as _Json).values.any((value) => value != null)) {
      _invalid();
    }
    return SummonPreview._(
      d['title'] as String,
      Map.unmodifiable(labels),
      Map.unmodifiable(requiredById),
    );
  }
}

class SummonPreviewSlot extends StatefulWidget {
  final SummonPreviewHost host;
  final String Function() owner;
  final String Function() scene;

  const SummonPreviewSlot({
    super.key,
    required this.host,
    required this.owner,
    required this.scene,
  });

  @override
  State<SummonPreviewSlot> createState() => _SummonPreviewSlotState();
}

class _SummonPreviewSlotState extends State<SummonPreviewSlot>
    with WidgetsBindingObserver {
  SummonPreview? _preview;
  Timer? _expiry;
  bool _busy = false;
  bool _unavailable = false;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    widget.host.current.addListener(_reset);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(SummonPreviewSlot old) {
    super.didUpdateWidget(old);
    if (old.host != widget.host) {
      old.host.current.removeListener(_reset);
      widget.host.current.addListener(_reset);
      _clear();
    }
  }

  @override
  void dispose() {
    widget.host.current.removeListener(_reset);
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    super.dispose();
  }

  void _clear() {
    _epoch++;
    _expiry?.cancel();
    _busy = false;
    _unavailable = false;
    _preview = null;
  }

  void _reset() {
    if (mounted) setState(_clear);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _reset();
  }

  Future<void> _open(SummonLease lease) async {
    if (_busy || !_valid(lease)) return;
    final epoch = ++_epoch;
    setState(() {
      _busy = true;
      _unavailable = false;
    });
    try {
      final raw = await widget.host
          .take(lease, widget.owner(), widget.scene())
          .timeout(const Duration(seconds: 5));
      if (!mounted || epoch != _epoch || !_valid(lease)) return;
      final preview = SummonPreview.parse(raw, lease);
      if (!_valid(lease)) return;
      _expiry = Timer(lease.remaining, _reset);
      setState(() => _preview = preview);
    } catch (_) {
      if (mounted && epoch == _epoch && _valid(lease)) {
        setState(() => _unavailable = true);
      }
    } finally {
      if (mounted && epoch == _epoch) setState(() => _busy = false);
    }
  }

  bool _valid(SummonLease lease) =>
      identical(widget.host.current.value, lease) &&
      widget.owner() == lease.owner &&
      widget.scene() == lease.scene &&
      lease.remaining > Duration.zero;

  @override
  Widget build(BuildContext context) {
    final lease = widget.host.current.value;
    if (lease == null || !_valid(lease)) return const SizedBox.shrink();
    final preview = _preview;
    if (preview != null) {
      return Card(
        key: const Key('summon-preview'),
        child: SizedBox(
          height: 160,
          child: ListView(
            children: [
              ListTile(
                title: Text(preview.title),
                subtitle: const Text('Summon 只读预览'),
                trailing: IconButton(
                  tooltip: '关闭预览',
                  icon: const Icon(Icons.close),
                  onPressed: _reset,
                ),
              ),
              for (final entry in preview._labelsById.entries)
                ListTile(
                  dense: true,
                  title: Text(entry.value),
                  trailing: preview._requiredById[entry.key] == true
                      ? const Text('必填')
                      : null,
                ),
            ],
          ),
        ),
      );
    }
    if (_busy) return const Text('Summon 预览载入中');
    if (_unavailable) return const Text('Summon 预览不可用');
    if (!widget.host.eligible(lease, widget.owner(), widget.scene())) {
      return const SizedBox.shrink();
    }
    return TextButton(
      key: const Key('summon-open'),
      onPressed: () => _open(lease),
      child: const Text('查看 Summon 临时表单'),
    );
  }
}
