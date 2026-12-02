"""One SDL output for navigation. The GUI only posts timestamped cues."""
import os
from array import array
import queue
import sys
import threading
import time

from PyQt5.QtCore import QObject, pyqtSlot
from navigation_sounds import CUES


class NavigationSounds(QObject):
    def __init__(self, directories):
        super().__init__()
        self.requests = queue.Queue(maxsize=8)
        self.closing = threading.Event()
        self.audible = threading.Event()
        self.audible.set()
        self.worker = threading.Thread(target=self._run, args=(directories,), daemon=True)
        self.worker.start()

    @pyqtSlot(str, float, float)
    def play(self, cue, left, right):
        try:
            self.requests.put_nowait((time.monotonic(), cue, left, right))
        except queue.Full:
            pass

    def close(self):
        self.closing.set()
        self.play("", 0, 0)
        self.worker.join(timeout=1)

    @pyqtSlot(bool)
    def setAudible(self, value):
        if value:
            self.audible.set()
        else:
            self.audible.clear()
        self.play("", 0, 0)

    def _run(self, directories):
        os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
        from pygame import mixer, error
        try:
            paths = {}
            for directory in reversed(directories):
                paths.update({cue: directory / (cue + ".wav") for cue in CUES
                              if (directory / (cue + ".wav")).is_file()})
            if not paths:
                return
            samples = {}
            while not self.closing.is_set():
                if self.audible.is_set() and not mixer.get_init():
                    mixer.init(frequency=48000, size=-16, channels=2, buffer=512)
                    mixer.set_num_channels(10)
                    samples = {cue: mixer.Sound(str(path)) for cue, path in paths.items()}
                    for sample in samples.values():
                        peak = max(map(abs, array("h", sample.get_raw())), default=0)
                        if peak > 2949:
                            sample.set_volume(2949 / peak)
                    channels = [mixer.Channel(i) for i in range(10)]
                elif not self.audible.is_set() and mixer.get_init():
                    samples.clear()
                    mixer.quit()
                started, cue, left, right = self.requests.get()
                if cue not in samples or time.monotonic() - started > 0.09:
                    continue
                pool = channels[6:] if cue.startswith("navigation_") else channels[:6]
                for channel in pool:
                    if not channel.get_busy():
                        channel.set_volume(left, right)
                        channel.play(samples[cue])
                        break
        except (error, OSError) as exc:
            print(f"Navigation audio unavailable: {exc}", file=sys.stderr)
        finally:
            if mixer.get_init():
                mixer.quit()
