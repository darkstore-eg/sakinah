"""Read a remote ZIP over HTTP range requests (stdlib only)."""
import io, time, urllib.request, sys

class HttpFile(io.RawIOBase):
    def __init__(self, url):
        self.url = url
        self.size = None
        for attempt in range(6):
            try:
                req = urllib.request.Request(url, method="HEAD")
                with urllib.request.urlopen(req, timeout=60) as r:
                    self.size = int(r.headers["Content-Length"])
                break
            except Exception:
                time.sleep(2 + attempt)
        if self.size is None:
            raise IOError("cannot stat remote file")
        self.pos = 0
        self._cache = {}

    def readable(self): return True
    def seekable(self): return True
    def tell(self): return self.pos
    def seek(self, off, whence=0):
        if whence == 0: self.pos = off
        elif whence == 1: self.pos += off
        else: self.pos = self.size + off
        return self.pos

    def _fetch(self, start, end):
        key = (start, end)
        if key in self._cache: return self._cache[key]
        data = None
        for attempt in range(6):
            try:
                req = urllib.request.Request(self.url, headers={"Range": "bytes=%d-%d" % (start, end)})
                with urllib.request.urlopen(req, timeout=90) as r:
                    data = r.read()
                break
            except Exception as exc:
                time.sleep(2 + attempt)
        if data is None:
            raise IOError("range %d-%d failed after retries" % (start, end))
        if len(self._cache) > 400: self._cache.clear()
        self._cache[key] = data
        return data

    def read(self, n=-1):
        if n is None or n < 0: n = self.size - self.pos
        if n == 0 or self.pos >= self.size: return b""
        end = min(self.pos + n, self.size) - 1
        data = self._fetch(self.pos, end)
        self.pos += len(data)
        return data

    def readinto(self, b):
        data = self.read(len(b)); b[:len(data)] = data; return len(data)

if __name__ == "__main__":
    import zipfile
    url, outdir = sys.argv[1], sys.argv[2]
    patterns = [p.lower() for p in sys.argv[3:]]
    import os
    os.makedirs(outdir, exist_ok=True)
    f = HttpFile(url)
    print("remote size %.0f MB" % (f.size/1048576))
    zf = zipfile.ZipFile(io.BufferedReader(f, buffer_size=1 << 16))
    names = [n for n in zf.namelist() if any(p in n.lower() for p in patterns)]
    print("matches:", len(names))
    for n in names[:12]: print("  ", n)
    for n in names:
        dest = os.path.join(outdir, os.path.basename(n))
        with zf.open(n) as src, open(dest, "wb") as dst:
            dst.write(src.read())
        print("extracted %s (%.1f MB)" % (os.path.basename(n), os.path.getsize(dest)/1048576))
