import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum BroadcastApplicationKind { firmOfficial, personal }

enum BroadcastConditions { unknown, notMet, met }

@immutable
class BroadcastApplicationConditions {
  const BroadcastApplicationConditions({
    required this.firmOfficial,
    required this.personal,
  });

  final BroadcastConditions firmOfficial;
  final BroadcastConditions personal;

  BroadcastConditions forKind(BroadcastApplicationKind kind) {
    switch (kind) {
      case BroadcastApplicationKind.firmOfficial:
        return firmOfficial;
      case BroadcastApplicationKind.personal:
        return personal;
    }
  }
}

enum _FixedPoint {
  library('示例地点：图书馆', '示例行政区：北区'),
  station('示例地点：车站', '示例行政区：南区');

  const _FixedPoint(this.label, this.district);
  final String label;
  final String district;
}

enum _Scope { radius, administrative }

@immutable
class _Draft {
  const _Draft(this.kind, this.point, this.scope, this.radiusMetres);

  final BroadcastApplicationKind kind;
  final _FixedPoint point;
  final _Scope scope;
  final int? radiusMetres;
}

/// Explicit local fixture. Eligibility values do not implement BP14 policy.
class BroadcastApplicationPreviewPage extends StatefulWidget {
  const BroadcastApplicationPreviewPage({super.key, required this.conditions});

  final ValueListenable<BroadcastApplicationConditions> conditions;

  @override
  State<BroadcastApplicationPreviewPage> createState() =>
      _BroadcastApplicationPreviewPageState();
}

class _BroadcastApplicationPreviewPageState
    extends State<BroadcastApplicationPreviewPage> {
  BroadcastApplicationKind? _selected;
  _FixedPoint? _point;
  _Scope? _scope;
  int? _radiusMetres;
  _Draft? _prepared;
  int _epoch = 0;

  void _conditionsChanged() {
    setState(() {
      _epoch++;
      final prepared = _prepared;
      if (prepared != null &&
          widget.conditions.value.forKind(prepared.kind) !=
              BroadcastConditions.met) {
        _prepared = null;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    widget.conditions.addListener(_conditionsChanged);
  }

  @override
  void didUpdateWidget(BroadcastApplicationPreviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.conditions, widget.conditions)) {
      oldWidget.conditions.removeListener(_conditionsChanged);
      widget.conditions.addListener(_conditionsChanged);
      _epoch++;
      _selected = null;
      _point = null;
      _scope = null;
      _radiusMetres = null;
      _prepared = null;
    }
  }

  @override
  void dispose() {
    widget.conditions.removeListener(_conditionsChanged);
    super.dispose();
  }

  String _kindLabel(BroadcastApplicationKind kind) =>
      kind == BroadcastApplicationKind.firmOfficial ? '企业官方广播' : '个人广播';

  String _conditionLabel(BroadcastConditions value) {
    switch (value) {
      case BroadcastConditions.unknown:
        return '条件待确认';
      case BroadcastConditions.notMet:
        return '演示条件未满足';
      case BroadcastConditions.met:
        return '演示条件已满足';
    }
  }

  String _scopeLabel(_Scope scope) => scope == _Scope.radius ? '周边半径' : '行政区';

  String _scopeSummary(_Draft draft) => draft.scope == _Scope.radius
      ? '周边半径：${draft.radiusMetres} 米'
      : draft.point.district;

  @override
  Widget build(BuildContext context) {
    final source = widget.conditions;
    final read = source.value;
    final epoch = _epoch;
    final kind = _selected;
    final route = ModalRoute.of(context);
    final point = _point;
    final scope = _scope;
    final radius = _radiusMetres;
    final draft = _prepared;
    bool current() => mounted && route?.isCurrent == true && epoch == _epoch;
    void update(void Function() change) {
      if (!current()) return;
      setState(() {
        _epoch++;
        change();
        _prepared = null;
      });
    }

    final canPrepare = kind != null &&
        point != null &&
        scope != null &&
        (scope != _Scope.radius || radius != null) &&
        draft == null &&
        read.forKind(kind) == BroadcastConditions.met;
    return Scaffold(
      appBar: AppBar(title: const Text('申请固定广播预演')),
      body: ListView(
        children: [
          const ListTile(title: Text('离线预演，不提交申请，不开通广播')),
          for (final option in BroadcastApplicationKind.values)
            RadioListTile<BroadcastApplicationKind>(
              title: Text(_kindLabel(option)),
              subtitle: Text(_conditionLabel(read.forKind(option))),
              value: option,
              groupValue: kind,
              onChanged: (picked) {
                if (picked != _selected) update(() => _selected = picked);
              },
            ),
          ListTile(
            title: const Text('固定地图地点（离线示例）'),
            trailing: DropdownButton<_FixedPoint>(
              key: const ValueKey('bp14-point'),
              hint: const Text('选择示例地点'),
              value: point,
              items: [
                for (final location in _FixedPoint.values)
                  DropdownMenuItem(
                    value: location,
                    child: Text(location.label),
                  ),
              ],
              onChanged: (picked) {
                if (picked != point) update(() => _point = picked);
              },
            ),
          ),
          ListTile(
            title: const Text('地理范围'),
            trailing: DropdownButton<_Scope>(
              key: const ValueKey('bp14-scope'),
              hint: const Text('选择范围'),
              value: scope,
              items: [
                for (final option in _Scope.values)
                  DropdownMenuItem(
                    value: option,
                    child: Text(_scopeLabel(option)),
                  ),
              ],
              onChanged: (picked) {
                if (picked == scope) return;
                update(() {
                  _scope = picked;
                  _radiusMetres = null;
                });
              },
            ),
          ),
          if (scope == _Scope.radius)
            ListTile(
              title: const Text('半径（离线示例）'),
              trailing: DropdownButton<int>(
                key: const ValueKey('bp14-radius'),
                hint: const Text('选择半径'),
                value: radius,
                items: const [
                  DropdownMenuItem(value: 1000, child: Text('1000 米')),
                  DropdownMenuItem(value: 5000, child: Text('5000 米')),
                ],
                onChanged: (picked) {
                  if (picked != radius) update(() => _radiusMetres = picked);
                },
              ),
            ),
          if (scope == _Scope.administrative && point != null)
            ListTile(subtitle: Text(point.district)),
          ListTile(
            title: FilledButton(
              onPressed: !canPrepare
                  ? null
                  : () {
                      if (!current() ||
                          _selected != kind ||
                          !identical(source, widget.conditions) ||
                          source.value.forKind(kind) !=
                              BroadcastConditions.met) {
                        return;
                      }
                      setState(() {
                        _epoch++;
                        _prepared = _Draft(kind, point, scope,
                            scope == _Scope.radius ? radius : null);
                      });
                    },
              child: const Text('准备本地申请'),
            ),
          ),
          if (draft != null) ...[
            ListTile(
              title: Text('已准备：${_kindLabel(draft.kind)}'),
              subtitle: const Text('未提交，也未取得推送或感知权限'),
            ),
            ListTile(
              title: Text('草稿 · ${draft.point.label}'),
              subtitle: Text('草稿 · ${_scopeSummary(draft)}'),
            ),
          ],
        ],
      ),
    );
  }
}
