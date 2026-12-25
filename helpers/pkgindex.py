import sys, os, lzma, urllib.request
MIRROR = "https://deb.debian.org/debian"
cache = "/usr/local/tmp/tarn-dl/Packages.xz"
if not os.path.exists(cache) or os.path.getsize(cache) < 100000:
    req = urllib.request.Request(f"{MIRROR}/dists/sid/main/binary-amd64/Packages.xz",
                                 headers={"User-Agent": "tarn-install/1.0"})
    with urllib.request.urlopen(req, timeout=300) as r, open(cache + ".part", "wb") as f:
        while True:
            c = r.read(1 << 20)
            if not c: break
            f.write(c)
    os.replace(cache + ".part", cache)
want = set(sys.argv[1:])
pkgs = {}
with lzma.open(cache, "rt", errors="ignore") as f:
    name = None
    for line in f:
        if line.startswith("Package: "):
            name = line[9:].strip()
        elif line.startswith("Filename: ") and name in want and name not in pkgs:
            pkgs[name] = line[10:].strip()
for p in want:
    if p in pkgs:
        print(f"{MIRROR}/{pkgs[p]}")
    else:
        print(f"MISSING {p}", file=sys.stderr)
