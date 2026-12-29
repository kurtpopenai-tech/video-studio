"""The app's folder moved by hand: its channels and their chats follow; nothing else changes."""
import _path  # noqa: F401
import json, os, re, tempfile
from unittest.mock import patch
import config

with tempfile.TemporaryDirectory() as T:
    T = os.path.realpath(T); old, new = os.path.join(T, "Downloads", "vs-main"), os.path.join(T, "CLAUDE CODE", "Claude Sandbox", "Video Studio")
    slug = lambda p: re.sub(r"[^A-Za-z0-9]", "-", p)
    projects = os.path.join(T, ".claude", "projects"); chat = os.path.join(projects, slug(old) + "-videos-mb"); other = os.path.join(projects, "-else")
    for d in (os.path.join(new, "videos", "mb"), chat, other, os.path.join(T, "keep")): os.makedirs(d)
    open(os.path.join(chat, "a.jsonl"), "w").write("{}")
    chs = [{"id": "mb", "cwd": os.path.join(old, "videos", "mb")}, {"id": "gone", "cwd": os.path.join(old, "videos", "gone")}, {"id": "x", "cwd": os.path.join(T, "keep")}]
    J = os.path.join(new, "channels.json"); json.dump(chs, open(J, "w"))
    with patch.multiple(config, ROOT=new, VIDEOS=os.path.join(new, "videos"), CHJSON=J, SKILLS=os.path.join(T, ".claude", "skills")):
        config.follow_move(); got = json.load(open(J))
        assert [c["cwd"] for c in got] == [os.path.join(new, "videos", "mb"), chs[1]["cwd"], chs[2]["cwd"]]
        assert os.path.isfile(os.path.join(projects, slug(new) + "-videos-mb", "a.jsonl")) and os.path.isfile(os.path.join(chat, "a.jsonl")) and len(os.listdir(projects)) == 3
        at = os.stat(J).st_mtime_ns; config.follow_move(); assert os.stat(J).st_mtime_ns == at  # nothing moved: nothing written
print("MOVE_OK")
