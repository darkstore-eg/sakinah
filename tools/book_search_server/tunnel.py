"""Expose the search service through an outbound tunnel, so it needs no public IP.

Panel hosts hand out no public address and no open inbound port, but the
container does have outbound internet. Cloudflare's quick tunnel turns that into
a public HTTPS URL from inside:

    python3 tunnel.py 8080        # standalone, for testing
    # from app.py:  tunnel.start(port)   -> daemon thread, restarts itself

Limitations, stated plainly:
  * a quick-tunnel hostname is random and changes on every restart, so the app
    cannot hard-code it; something has to read the URL each time;
  * Cloudflare may rate-limit or block quick tunnels;
  * traffic is decrypted at Cloudflare, so it is not end-to-end private.
"""
import os
import platform
import resource
import shutil
import re
import subprocess
import sys
import threading
import time
import urllib.request

URL_RE = re.compile(r"https://[a-z0-9][a-z0-9-]*\.trycloudflare\.com")
HERE = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.join(HERE, "bin", "cloudflared")
DL = "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-%s"


def arch():
    m = platform.machine().lower()
    return {"x86_64": "amd64", "amd64": "amd64", "aarch64": "arm64", "arm64": "arm64"}.get(m, "amd64")


def ensure_binary(log):
    if os.path.exists(BIN) and os.access(BIN, os.X_OK):
        return BIN
    os.makedirs(os.path.dirname(BIN), exist_ok=True)
    url = DL % arch()
    log("[tunnel] downloading %s" % url)
    tmp = BIN + ".part"
    urllib.request.urlretrieve(url, tmp)
    os.replace(tmp, BIN)
    os.chmod(BIN, 0o755)
    return BIN


def _limits(log):
    """Panels cap address space (RLIMIT_AS). Go binaries reserve a large arena at
    startup and die with 'failed to reserve page summary memory' under a 512 MB
    cap, so raise the soft limit to whatever the hard limit allows."""
    try:
        soft, hard = resource.getrlimit(resource.RLIMIT_AS)
        log("[tunnel] RLIMIT_AS soft=%s hard=%s" % (soft, hard))
        if soft != resource.RLIM_INFINITY:
            resource.setrlimit(resource.RLIMIT_AS, (hard, hard))
            soft2, _ = resource.getrlimit(resource.RLIMIT_AS)
            log("[tunnel] soft limit now %s" % (soft2,))
    except Exception as exc:
        log("[tunnel] could not raise RLIMIT_AS: %s" % exc)
    for tool in ("ssh", "curl", "wget", "pip3"):
        log("[tunnel] %s: %s" % (tool, shutil.which(tool) or "not installed"))


def run(port, log=print, on_url=None):
    """Keep a quick tunnel alive for the life of the process."""
    _limits(log)
    try:
        binp = ensure_binary(log)
    except Exception as exc:
        log("[tunnel] download failed: %s" % exc)
        return False
    try:
        v = subprocess.run([binp, "--version"], capture_output=True, text=True, timeout=30)
        log("[tunnel] %s" % (v.stdout.strip() or v.stderr.strip() or "cloudflared")[:100])
    except Exception as exc:
        log("[tunnel] cannot execute the downloaded binary: %s" % exc)
        return False

    backoff = 5
    attempts = 0
    while attempts < 3:
        attempts += 1
        cmd = [binp, "tunnel", "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port]
        log("[tunnel] starting cloudflared for 127.0.0.1:%d" % port)
        try:
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, bufsize=1)
        except Exception as exc:
            log("[tunnel] could not start cloudflared: %s" % exc)
            return False
        announced = False
        for line in proc.stdout:
            line = line.rstrip()
            found = URL_RE.search(line)
            if found:
                announced = True
                log("[tunnel] PUBLIC URL: %s" % found.group(0))
                log("[tunnel] health:     %s/health" % found.group(0))
                if on_url:
                    on_url(found.group(0))
            elif line and ("ERR" in line or "failed" in line.lower() or "error" in line.lower()):
                log("[tunnel] %s" % line[:220])
        proc.wait()
        if not announced:
            log("[tunnel] no URL was issued before it exited (rc=%s)" % proc.returncode)
        log("[tunnel] exited rc=%s; restarting in %ds" % (proc.returncode, backoff))
        time.sleep(backoff)
        backoff = min(backoff * 2, 120)
    log("[tunnel] giving up after %d attempts" % attempts)
    return False


def start(port, log=print, on_url=None):
    thread = threading.Thread(target=run, args=(port, log, on_url), daemon=True)
    thread.start()
    return thread


if __name__ == "__main__":
    run(int(sys.argv[1]) if len(sys.argv) > 1 else 8080)
