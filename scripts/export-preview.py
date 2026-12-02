"""Read the launcher's visual assets and saved state on webOS, streaming an archive to stdout."""
import hashlib
import io
import json
from pathlib import Path
import sqlite3
import subprocess
import sys
import tarfile

ROOT = Path("/var/lib/atlauncher")
APP_ID = "com.ratelimits.atlauncher"


def settings(service, payload):
    with subprocess.Popen(["luna-send", "-w", "4000", "-n", "1", "luna://" + service, json.dumps(payload)],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as proc:
        proc.wait(timeout=6)
        result = json.load(proc.stdout)
        if not result.get("returnValue"):
            raise RuntimeError("Cannot read TV settings from " + service)
        return result


def export():
    db_name = hashlib.md5(b"atlauncher").hexdigest() + ".sqlite"
    db_file = Path.home() / ".local/share" / APP_ID / "QML/OfflineStorage/Databases" / db_name
    with sqlite3.connect(db_file.as_uri() + "?mode=ro", uri=True) as db:
        state = {k: json.loads(v) for k, v in db.execute("SELECT k,v FROM kv WHERE k IN "
                 "('order','hidden','seen','prefs','inputInventory','tmdb')")}
    method = "com.webos.settingsservice/getSystemSettings"
    options = settings(method, {"category": "option", "keys": ["smartServiceCountryCode2", "country"]})["settings"]
    language = settings(method, {"keys": ["localeInfo"]})["settings"]["localeInfo"]["locales"]["UI"]
    clock = settings("com.webos.service.systemservice/getPreferences", {"keys": ["timeFormat"]})
    model = {"state": state, "region": options.get("smartServiceCountryCode2") or options.get("country"),
             "language": language, "timeFormat": clock.get("timeFormat", "HH24")}
    files = [ROOT / "apps.json"]
    if (ROOT / "profile.json").is_file():
        files.append(ROOT / "profile.json")
    for name in ("appicons", "storeicons", "custom", "fonts"):
        files.extend(p for p in (ROOT / name).rglob("*") if p.is_file() and
                     p.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp", ".svg", ".otf", ".ttf", ".json"})
    for cue in ("focus_change_app_icon", "focus_change_small", "focus_change_large",
                "navigation_push", "navigation_pop"):
        sound = ROOT / "custom/sounds" / (cue + ".wav")
        if sound.is_file():
            files.append(sound)
    with tarfile.open(fileobj=sys.stdout.buffer, mode="w|gz", compresslevel=2, dereference=True) as out:
        for path in files:
            path.resolve().relative_to(ROOT)
            out.add(path, arcname=path.relative_to(ROOT), recursive=False)
        data = json.dumps(model, ensure_ascii=False).encode()
        entry = tarfile.TarInfo("snapshot.json")
        entry.size = len(data)
        out.addfile(entry, io.BytesIO(data))


if __name__ == "__main__":
    export()
