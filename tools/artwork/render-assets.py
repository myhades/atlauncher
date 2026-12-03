#!/usr/bin/env python3
"""Render the launcher icons with headless Chrome on macOS."""
import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
ICONS = ROOT / 'assets/ui/launcher'
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
TMP = pathlib.Path(tempfile.mkdtemp())

def shot(html, w, h, out):
    page = TMP / 'p.html'
    page.write_text(html)
    subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
                    '--default-background-color=00000000', f'--window-size={w},{h}', f'--screenshot={out}', page.as_uri()],
                   check=True, stderr=subprocess.DEVNULL)

# App icon: a frosted Dock holding three tiles, on a deep blue-to-black ground (square, as webOS draws it).
def app_icon(out, size):
    s = size / 400
    shot(f'''<html><body style="margin:0;width:{size}px;height:{size}px;background:radial-gradient(circle at 30% 20%,#3b4a7a 0%,#141a33 55%,#05060c 100%);position:relative;overflow:hidden">
<div style="position:absolute;left:{40*s}px;top:{150*s}px;width:{320*s}px;height:{110*s}px;border-radius:{40*s}px;
 background:linear-gradient(180deg,rgba(255,255,255,.22),rgba(255,255,255,.08));box-shadow:inset {2*s}px {2*s}px 0 rgba(255,255,255,.45),0 {12*s}px {30*s}px rgba(0,0,0,.45)"></div>
{''.join(f'<div style="position:absolute;left:{(62 + i*98)*s}px;top:{170*s}px;width:{82*s}px;height:{70*s}px;border-radius:{16*s}px;background:{c}"></div>' for i, c in enumerate(['#f2f2f7','#6e8bff','#2f2f36']))}
</body></html>''', size, size, out)
app_icon(ICONS / 'icon-large.png', 130)
app_icon(ICONS / 'icon.png', 80)
app_icon(ICONS / 'app-icon-large.png', 400)
print('rendered into', ICONS)
