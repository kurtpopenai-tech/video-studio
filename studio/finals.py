"""The folder outside the app where finished videos are also copied (Setup page), as <folder>/<channel>/<episode>/.
The app's own files stay where they are. Each finished file is copied once: a copy the user deletes or renames does not come back.
"""
import config, episodes, support
import json, os, shutil, sys, threading, time

DONE = os.path.join(config.ROOT, "finals.json")  # {folder: {source file inside the app: [size, mtime]}} already copied; user data, kept out of git
_lock, _seen = threading.Lock(), {}


def choose(body):
    """{"pick": true}: the system's folder window; {"folder": path}; {"folder": ""} stops the copies. Returns (answer, http status)."""
    folder = body.get("folder")
    if body.get("pick"):
        w = next(iter(getattr(sys.modules.get("webview"), "windows", [])), None)
        if not w: return {"typed": True}, 200  # in a browser: the page asks for the path
        got = w.create_file_dialog(sys.modules["webview"].FileDialog.FOLDER, directory=config.load_prefs().get("finals") or os.path.expanduser("~"))
        if not got: return {"finals": config.load_prefs().get("finals", "")}, 200  # cancelled
        folder = got if isinstance(got, str) else got[0]
    if not isinstance(folder, str): return {"error": "bad folder"}, 400
    folder = os.path.expanduser(folder.strip())
    if folder:
        real = os.path.realpath(folder)
        if not os.path.isabs(folder) or not os.path.isdir(folder): return {"error": "Essa pasta não existe."}, 400
        if real == os.path.realpath(config.ROOT) or real.startswith(os.path.realpath(config.ROOT) + os.sep): return {"error": "Escolha uma pasta fora da pasta do app."}, 400
        if not os.access(folder, os.W_OK): return {"error": "O app não consegue gravar nessa pasta."}, 400
    config.save_finals(folder)
    return {"finals": folder}, 200


def copy_new():
    """One pass. A file counts as finished when its size and date are the same as in the pass before (it may still be being written)."""
    folder = config.load_prefs().get("finals")
    if not folder or not os.path.isdir(folder): return []  # not chosen, or its disk is not connected now
    made = []
    with _lock:
        try:
            with open(DONE, encoding="utf-8") as f: done = json.load(f)
        except (OSError, ValueError): done = {}
        mine = done.setdefault(folder, {})
        for ch in list(config.CHANNELS):
            for slug, _, files in episodes.scan(ch):
                notes = [os.path.join(d, "ENTREGA.txt") for d in {os.path.dirname(f) for f in files}]  # title and description
                for f in [*files, *(n for n in notes if os.path.isfile(n))]:
                    try: st = os.stat(f)
                    except OSError: continue
                    mark, key = [st.st_size, st.st_mtime], os.path.relpath(f, config.ROOT)  # relative: the app's folder may move
                    before, _seen[f] = _seen.get(f), mark
                    if mine.get(key) == mark or before != mark: continue
                    dst = os.path.join(folder, "".join("-" if c in '/\\:*?"<>|' else c for c in ch["name"]).strip(". ") or ch["id"], slug)
                    os.makedirs(dst, exist_ok=True)
                    name, ext = os.path.splitext(os.path.basename(f)); to, n = os.path.join(dst, name + ext), 1
                    while os.path.exists(to): n += 1; to = os.path.join(dst, f"{name}_v{n}{ext}")  # never over a file that is there
                    part = to + ".part"
                    try: shutil.copy2(f, part); os.rename(part, to)
                    except OSError:
                        if os.path.exists(part): os.remove(part)
                        raise
                    mine[key] = mark; made.append(to)
                    with open(DONE, "w", encoding="utf-8") as h: json.dump(done, h, ensure_ascii=False, indent=1)
    return made


def loop():
    last = ""
    while True:
        try: copy_new(); last = ""
        except Exception as e:  # a full disk, a removed folder: said once in the log, tried again
            if str(e) != last: support.log_error("copy of a finished video", e); last = str(e)
        time.sleep(10)
