"""Download only the Godot web export template from the official release.

The full template package is over 1 GB. This reads the few megabytes we need
out of it with HTTP range requests.

Usage: python3 tools/fetch_web_template.py <version, e.g. 4.8> <output folder>
"""
import io
import os
import sys
import urllib.request
import zipfile

URL = ("https://github.com/godotengine/godot/releases/download/"
       "{v}-stable/Godot_v{v}-stable_export_templates.tpz")
FILES = ["templates/version.txt", "templates/web_nothreads_release.zip"]


class RemoteFile(io.RawIOBase):
    def __init__(self, url):
        self.url = url
        self.pos = 0
        with self._get(0, 0) as r:
            self.size = int(r.headers["Content-Range"].split("/")[1])

    def _get(self, first, last):
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={first}-{last}"})
        return urllib.request.urlopen(req)

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = {0: offset, 1: self.pos + offset, 2: self.size + offset}[whence]
        return self.pos

    def readinto(self, buf):
        if self.pos >= self.size:
            return 0
        last = min(self.size, self.pos + len(buf)) - 1
        with self._get(self.pos, last) as r:
            data = r.read()
        buf[:len(data)] = data
        self.pos += len(data)
        return len(data)


version, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
package = zipfile.ZipFile(io.BufferedReader(RemoteFile(URL.format(v=version)), 4 << 20))
for name in FILES:
    with open(os.path.join(out, os.path.basename(name)), "wb") as f:
        f.write(package.read(name))
print("Web template ready in", out)
