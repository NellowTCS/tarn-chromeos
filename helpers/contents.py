import sys, os, gzip, urllib.request
MIRROR = "https://deb.debian.org/debian"
gz = "/usr/local/tmp/tarn-dl/Contents-amd64.gz"
idx = "/usr/local/tmp/tarn-dl/soname-index.txt"
if not os.path.exists(gz) or os.path.getsize(gz) < 1000000:
    last = None
    for url in (f"{MIRROR}/dists/sid/main/Contents-amd64.gz",
                f"{MIRROR}/dists/sid/Contents-amd64.gz"):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "tarn-install/1.0"})
            with urllib.request.urlopen(req, timeout=600) as r, open(gz + ".part", "wb") as f:
                while True:
                    c = r.read(1 << 20)
                    if not c: break
                    f.write(c)
            os.replace(gz + ".part", gz)
            last = None
            break
        except Exception as e:
            last = e
    if last:
        raise SystemExit(f"Contents download failed: {last}")
if not os.path.exists(idx):
    print("building soname index (one-time, ~1-2 min)...", flush=True)
    with gzip.open(gz, "rt", errors="ignore") as f, open(idx + ".part", "w") as out:
        for line in f:
            if ".so" not in line or "/x86_64-linux-gnu/" not in line:
                continue
            head, _, tail = line.partition("  ")
            base = head.rsplit("/", 1)[-1]
            if not base.startswith("lib") or ".so." not in base:
                continue
            cands = [p.strip().split("/")[-1] for p in tail.strip().split(",")]
            cands = [p for p in cands if not (p.endswith("-dev") or p.endswith("-dbg") or
                                              p.endswith("-dbg") or "snapshot" in p)]
            if not cands:
                continue
            stem = base.split(".so.")[0].lstrip("lib").lower()
            best = cands[-1]
            for p in cands:
                if p.lower().lstrip("lib").startswith(stem[:6]):
                    best = p
                    break
            out.write(f"{base} {best}\n")
    os.replace(idx + ".part", idx)
want = set(sys.argv[1:])
with open(idx) as f:
    for line in f:
        parts = line.split()
        if parts and parts[0] in want:
            print(parts[0], parts[1])
            want.discard(parts[0])
for s in sorted(want):
    print(f"{s} ???", file=sys.stderr)
