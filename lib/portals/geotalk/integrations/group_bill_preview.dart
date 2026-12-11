/// One synthetic group-chat consumption bill, never a payment instruction.
class GroupBillExample {
  GroupBillExample({
    required this.id,
    required this.groupId,
    required this.label,
    required Map<String, int> participantUnits,
  }) : _participantUnits = Map.unmodifiable(participantUnits);

  final String id;
  final String groupId;
  final String label;
  final Map<String, int> _participantUnits;

  bool get _valid =>
      id.isNotEmpty &&
      groupId.isNotEmpty &&
      label.trim().isNotEmpty &&
      _participantUnits.isNotEmpty &&
      _participantUnits.entries.every((entry) =>
          entry.key.isNotEmpty && entry.value > 0 && entry.value <= 1000000);
}

/// Opaque to other preview instances, including after an identical refresh.
class GroupBillChoice {
  const GroupBillChoice._(this.label);

  final String label;
}

/// Exposes only the fixture viewer's allocation, in fictional units.
class GroupBillReview {
  const GroupBillReview._(this.label, this.viewerUnits);

  final String label;
  final int viewerUnits;
}

/// Read-only projection of one host-supplied, synthetic group membership view.
/// Install a new projection when the group, viewer, or membership changes.
class GroupBillPreview {
  GroupBillPreview({
    required String groupId,
    required String viewerId,
    required bool isMember,
    required Iterable<GroupBillExample> examples,
  }) {
    if (groupId.isEmpty || viewerId.isEmpty || !isMember) return;
    final byId = <String, List<GroupBillExample>>{};
    for (final entry in examples.where((entry) => entry.groupId == groupId)) {
      (byId[entry.id] ??= []).add(entry);
    }
    for (final entries in byId.values) {
      // Reject every colliding record before checking the viewer's allocation.
      // Neither fixture order nor visibility can pick a winning record.
      if (entries.length != 1) continue;
      final example = entries.single;
      final units = example._participantUnits[viewerId];
      if (!example._valid || units == null) continue;
      final choice = GroupBillChoice._(example.label);
      _reviews[choice] = GroupBillReview._(example.label, units);
    }
  }

  final _reviews = Map<GroupBillChoice, GroupBillReview>.identity();

  /// Materialize the stable, unmodifiable choices once, on first access.
  late final List<GroupBillChoice> choices = List.unmodifiable(_reviews.keys);

  GroupBillReview? review(GroupBillChoice choice) => _reviews[choice];
}
