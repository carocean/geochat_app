"""Regenerate an offline GeoTalk fixture using the separately released AIWatch replay."""
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

PIN = "ef77e3ebff83970296f8b7892bbbf80449c13d8d"
SOURCE = "prototypes/cafe_text_replay.py"
SOURCE_SHA256 = "8d0b5049b1b30df177fe17cd2481a14da5b00b105ec8382116550e9dc749b4e1"
VENUE = "fixture-aiwatch-cafe"
SESSION = "fixture-session-aiwatch-bp7"


def load_pinned_replay(aiwatch):
    git = ["git", "-C", aiwatch]
    commit = subprocess.check_output(git + ["rev-parse", PIN + "^{commit}"])
    if commit.decode("ascii").strip() != PIN:
        raise ValueError("Unexpected AIWatch commit")
    raw = subprocess.check_output(git + ["show", f"{PIN}:{SOURCE}"])
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA256:
        raise ValueError("Unexpected AIWatch source digest")
    with tempfile.TemporaryDirectory(prefix="aiwatch-cafe-source-") as checkout:
        path = Path(checkout, "cafe_text_replay.py")
        path.write_bytes(raw)
        return runpy.run_path(str(path))


def project(view, sequence):
    """Fixture-only projection. Control flags and actor/event metadata never cross."""
    if (
        not isinstance(view, dict)
        or set(view) != {"surface", "composer", "lines", "local_send_events"}
        or view["surface"] != "read"
        or view["composer"] is not False
        or type(view["local_send_events"]) is not int
        or view["local_send_events"] != 0
        or not isinstance(view["lines"], list)
        or not 1 <= len(view["lines"]) <= 5
    ):
        return None
    texts = []
    for row in view["lines"]:
        if (
            not isinstance(row, dict)
            or set(row) != {"venue", "event_id", "text", "author"}
            or row["venue"] != VENUE
            or not isinstance(row["text"], str)
            or not row["text"].strip()
            or len(row["text"]) > 160
            or any(ord(c) < 32 or ord(c) == 127 or 0xD800 <= ord(c) <= 0xDFFF
                   for c in row["text"])
        ):
            return None
        texts.append(row["text"])
    return {
        "producer": "aiwatch-fixture",
        "schema": "geo.aiwatch.cafe.read.v1",
        "venue": VENUE,
        "session": SESSION,
        "sequence": sequence,
        "lines": texts,
    }


def build(aiwatch):
    api = load_pinned_replay(aiwatch)
    replay, message = api["CafeReplay"](), api["Message"]
    membership = replay.enter_fixture(VENUE)
    capture = {}
    capture["avatar"] = project(replay.view(), 1)
    assert replay.read(membership)
    capture["empty_read"] = project(replay.view(), 1)
    first = message(VENUE, "fixture-event-1", "桂花拿铁好了。", "fixture-author-a")
    assert replay.receive_fixture(membership, first)
    assert not replay.receive_fixture(membership, first)
    assert not replay.receive_fixture(
        membership, message("fixture-other", "foreign", "不要显示", "fixture-other")
    )
    capture["first_read"] = project(replay.view(), 1)
    assert replay.receive_fixture(
        membership, message(VENUE, "fixture-event-2", "窗边有空位。", "fixture-author-b")
    )
    capture["second_read"] = project(replay.view(), 2)
    assert replay.compose(membership)
    capture["composer"] = project(replay.view(), 3)
    assert replay.send_explicitly(membership, "fixture-sent", "本地模拟发出")
    capture["local_send"] = project(replay.view(), 3)
    replay.dismiss()
    assert replay.read(membership)
    capture["reopened_with_sent_history"] = project(replay.view(), 3)
    replay.leave()
    assert not replay.read(membership)
    capture["left"] = project(replay.view(), 3)
    return {"source_commit": PIN, "captures": capture}


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: replay_aiwatch_cafe.py /path/to/aiwatch-git-checkout")
    print(json.dumps(build(sys.argv[1]), ensure_ascii=False, indent=2))
