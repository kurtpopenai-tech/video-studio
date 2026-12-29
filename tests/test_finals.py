"""Finished videos copied to the user's folder: once, never over a file, never half a file."""
import _path  # noqa: F401
import json, os, tempfile
from unittest.mock import patch
import config, finals

with tempfile.TemporaryDirectory() as T:
    T = os.path.realpath(T); root, out = os.path.join(T, "app"), os.path.join(T, "My Videos"); e = os.path.join(root, "videos", "mb", "ep1", "entrega")
    os.makedirs(e); os.makedirs(out)
    ch = {"id": "mb", "name": "Money: Beans", "cwd": os.path.join(root, "videos", "mb"), "layout": "generic"}
    v = os.path.join(e, "ep1.mp4"); put = lambda p, t: open(p, "w").write(t)
    with patch.multiple(config, ROOT=root, PREFS=os.path.join(root, "prefs.json"), CHANNELS=[ch]), patch.object(finals, "DONE", os.path.join(root, "finals.json")):
        put(v, "one"); put(os.path.join(e, "ENTREGA.txt"), "title")
        assert finals.copy_new() == []  # no folder chosen
        assert finals.choose({"folder": os.path.join(T, "nope")})[1] == 400 and finals.choose({"folder": "relative"})[1] == 400
        assert finals.choose({"folder": root})[1] == 400 and finals.choose({"folder": e})[1] == 400 and finals.choose({})[1] == 400
        assert finals.choose({"pick": True}) == ({"typed": True}, 200)  # no app window here
        assert finals.choose({"folder": out}) == ({"finals": out}, 200)
        assert config.save_prefs({"lang": "en", "finals": "/etc"})["finals"] == out  # only through choose()
        assert finals.copy_new() == []  # first sight: it may still be being written
        got = os.path.join(out, "Money- Beans", "ep1"); assert len(finals.copy_new()) == 2 and sorted(os.listdir(got)) == ["ENTREGA.txt", "ep1.mp4"]
        assert finals.copy_new() == []
        os.remove(os.path.join(got, "ENTREGA.txt")); assert finals.copy_new() == []  # deleted by the user: stays deleted
        put(v, "second"); finals.copy_new(); finals.copy_new()
        assert open(os.path.join(got, "ep1.mp4")).read() == "one" and open(os.path.join(got, "ep1_v2.mp4")).read() == "second"
        with patch("shutil.copy2", side_effect=OSError("full")):
            put(v, "third!!"); finals.copy_new()
            try: finals.copy_new(); assert False
            except OSError: pass
        assert not [f for f in os.listdir(got) if f.endswith(".part")] and len(finals.copy_new()) == 1  # tried again
        assert finals.choose({"folder": ""}) == ({"finals": ""}, 200) and finals.copy_new() == []
print("FINALS_OK")
