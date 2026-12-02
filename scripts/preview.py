# /// script
# requires-python = ">=3.11,<3.14"
# dependencies = ["PyQt5==5.15.11"]
# ///
"""Open the working tree's QML against the latest private LG snapshot."""
import json
import os
from pathlib import Path, PurePosixPath
import re
import sys
from urllib.parse import unquote, urlsplit

from PyQt5.QtCore import QObject, QProcess, Qt, QUrl, pyqtSlot
from PyQt5.QtGui import QFontDatabase, QGuiApplication
from PyQt5.QtMultimedia import QSoundEffect
from PyQt5.QtQml import QQmlApplicationEngine
from navigation_sounds import CUES

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".preview"


def load_snapshot():
    name = (CACHE / "current.txt").read_text("ascii").strip()
    if not re.fullmatch(r"[0-9a-f]{32}", name):
        raise ValueError("Invalid preview snapshot ID")
    data = CACHE / "snapshots" / name
    model = json.loads((data / "snapshot.json").read_text("utf-8"))
    # Older snapshots store file URLs from the machine that performed the sync.
    for group in model["state"].get("tmdb", {}).get("items", {}).values():
        for item in group:
            for field in ("backdrop", "card", "logo"):
                value = item.get(field, "")
                if value.startswith("file:"):
                    _, marker, suffix = unquote(urlsplit(value).path).rpartition("/.preview/media/")
                    if not marker:
                        raise ValueError("Unrecognized local poster URL")
                    value = "media/" + suffix
                if value.startswith("media/"):
                    media_path = PurePosixPath(value)
                    if ".." in media_path.parts:
                        raise ValueError("Invalid relative media path")
                    # Image.source is a Qt URL; use the same spelling for cache-ready checks.
                    item[field] = QUrl.fromLocalFile(str(CACHE / media_path)).toString()
    apps = json.loads((data / "apps.json").read_text("utf-8"))["apps"]
    # Local artwork under review takes precedence across snapshot refreshes.
    overrides = CACHE / "custom/icons"
    for app in apps:
        icon = overrides / (app["id"] + ".png")
        if icon.is_file():
            app["customIcon"] = os.path.relpath(icon, data).replace(os.sep, "/")
    shelves = CACHE / "custom/shelves/index.json"
    for badges in (CACHE / "custom/media-badges", data / "custom/media-badges"):
        if badges.is_dir():
            model["badgeRoot"] = QUrl.fromLocalFile(str(badges)).toString() + "/"
            break
    if shelves.is_file():
        model["shelfOverrides"] = json.loads(shelves.read_text("utf-8"))
        for films in model["shelfOverrides"].values():
            for film in films:
                for field in ("backdrop", "card", "logo"):
                    if film.get(field):
                        asset = (shelves.parent / film[field]).resolve(strict=True)
                        film[field] = QUrl.fromLocalFile(str(asset)).toString()
    layer_index = data / "custom/layers/index.json"
    layers = json.loads(layer_index.read_text("utf-8")) if layer_index.is_file() else {}
    local_index = CACHE / "custom/layers/index.json"
    if local_index.is_file():
        for app_id, entry in json.loads(local_index.read_text("utf-8")).items():
            # Both indexes use TV data-root paths. Catalog resolves them against the snapshot.
            local = entry.copy()
            local["planes"] = [os.path.relpath(CACHE / p, data).replace(os.sep, "/") for p in entry["planes"]]
            if entry.get("mark"):
                local["mark"] = os.path.relpath(CACHE / entry["mark"], data).replace(os.sep, "/")
            layers[app_id] = local
    model.update(id=name, mediaRoot=QUrl.fromLocalFile(str(CACHE / "media")).toString(), dataPath=data.as_uri().removeprefix("file://"),
                 installed={app["id"]: app for app in apps}, layers=layers)
    return model


class NavigationSounds(QObject):
    """Use QSoundEffect directly because the Windows wheel lacks the QML video plugin dependency."""

    def __init__(self, snapshot):
        super().__init__()
        self.effects = {}
        for cue in CUES:
            path = CACHE / "custom/sounds" / (cue + ".wav")
            if not path.is_file():
                path = CACHE / "snapshots" / snapshot["id"] / "custom/sounds" / (cue + ".wav")
            if path.is_file():
                effect = QSoundEffect(self)
                effect.setSource(QUrl.fromLocalFile(str(path)))
                self.effects[cue] = effect

    @pyqtSlot(str)
    def play(self, cue):
        effect = self.effects.get(cue)
        if effect is not None and effect.status() == QSoundEffect.Ready:
            effect.play()


class Host(QObject):
    @pyqtSlot(str)
    def reload(self, focus):
        window = QGuiApplication.focusWindow()
        if window:
            rect = window.geometry()
            os.environ["ATLAUNCHER_PREVIEW_GEOMETRY"] = json.dumps(
                [rect.x(), rect.y(), rect.width(), rect.height(), int(window.windowState())])
        os.environ["ATLAUNCHER_PREVIEW_FOCUS"] = focus
        if QProcess.startDetached(sys.executable, [str(Path(__file__).resolve()), *sys.argv[1:]]):
            QGuiApplication.quit()


def main():
    snapshot = load_snapshot()
    os.environ["QML_XHR_ALLOW_FILE_READ"] = "1"
    snapshot["focus"] = os.environ.pop("ATLAUNCHER_PREVIEW_FOCUS", "")
    QGuiApplication.setAttribute(Qt.AA_EnableHighDpiScaling)
    QGuiApplication.setHighDpiScaleFactorRoundingPolicy(Qt.HighDpiScaleFactorRoundingPolicy.PassThrough)
    app = QGuiApplication(sys.argv)
    app.setOrganizationName("ATLauncher")
    app.setApplicationName("Desktop Preview")
    engine = QQmlApplicationEngine()
    sounds = NavigationSounds(snapshot)
    engine.rootContext().setContextProperty("previewNavigationSounds", sounds)
    engine.setOfflineStoragePath(str(CACHE / "local-state" / snapshot["id"]))
    host = Host()
    fonts = CACHE / "snapshots" / snapshot["id"] / "fonts"
    collection = CACHE / "fonts/PingFang.ttc"
    families = []
    if collection.is_file():
        font_id = QFontDatabase.addApplicationFont(str(collection))
        families = QFontDatabase.applicationFontFamilies(font_id) if font_id >= 0 else []
    font_files = {p.name: p.as_uri() for p in fonts.glob("*") if p.is_file()}
    font_files.update({p.name: p.as_uri() for p in (CACHE / "fonts").glob("ShelfUI*.ttf")})
    engine.rootContext().setContextProperty("launcherFonts", {
        "files": font_files,
        "fullChinese": {"PingFang SC", "PingFang TC"}.issubset(families),
    })
    engine.rootContext().setContextProperty("tvSnapshot", snapshot)
    engine.rootContext().setContextProperty("previewHost", host)
    engine.quit.connect(app.quit)
    engine.load(QUrl.fromLocalFile(str(ROOT / "app/preview.qml")))
    if not engine.rootObjects():
        return 1
    geometry = os.environ.pop("ATLAUNCHER_PREVIEW_GEOMETRY", "")
    if geometry:
        x, y, width, height, state = json.loads(geometry)
        window = engine.rootObjects()[0]
        if state == Qt.WindowNoState:
            window.showNormal()
            window.setGeometry(x, y, width, height)
        if state & Qt.WindowFullScreen:
            window.showFullScreen()
        elif state & Qt.WindowMaximized:
            window.showMaximized()
    if "--live-capture" in sys.argv:
        from preview_capture import serve
        server = serve(engine.rootObjects()[0])
    return app.exec_()


if __name__ == "__main__":
    sys.exit(main())
