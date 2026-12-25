import io, os, sys, tarfile, subprocess, urllib.request

def fetch(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 1000:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "tarn-install/1.0"})
    with urllib.request.urlopen(req, timeout=600) as r, open(dest + ".part", "wb") as f:
        while True:
            c = r.read(1 << 20)
            if not c: break
            f.write(c)
    os.replace(dest + ".part", dest)

def data_tar_stream(deb):
    fh = open(deb, "rb", buffering=0)
    fh.seek(8)
    while True:
        hdr = fh.read(60)
        if len(hdr) < 60:
            fh.close()
            raise SystemExit(f"no data.tar in {deb}")
        nm = hdr[0:16].rstrip(b"\n \x00").decode("ascii", "replace")
        sz = int(hdr[48:58].rstrip(b"\n \x00"))
        if nm.startswith("data.tar."):
            return fh, sz, nm
        fh.seek(sz + (sz % 2), 1)

def extract(deb, dest, want_exec=False):
    fh, sz, nm = data_tar_stream(deb)
    if nm.endswith(".zst"):
        proc = subprocess.Popen(["zstd", "-dc"], stdin=fh, stdout=subprocess.PIPE)
        stream = proc.stdout
    elif nm.endswith(".xz"):
        proc = subprocess.Popen(["xz", "-dc"], stdin=fh, stdout=subprocess.PIPE)
        stream = proc.stdout
    else:
        raise SystemExit(f"unsupported data tar: {nm}")
    n = 0
    with tarfile.open(fileobj=stream, mode="r|") as tf:
        for member in tf:
            if not member.isfile():
                continue
            name = member.name
            if want_exec:
                keep = ("webkitgtk-6.0" in name and ("/WebKit" in name or "MiniBrowser" in name)) or \
                       ("injected-bundle" in name and name.endswith(".so"))
            else:
                keep = ".so" in name and "/lib" in name
            if not keep:
                continue
            member.name = os.path.basename(name)
            out = os.path.join(dest, member.name)
            tf.extract(member, dest)   # stream mode overwrites deterministically
            n += 1
            szf = os.path.getsize(out)
            with open(out, "rb") as check:
                magic = check.read(4)
            if szf == 0 or magic != b"\x7fELF":
                print(f"  !! BAD ELF {member.name} ({szf}b) - removing", file=sys.stderr)
                os.remove(out)
            else:
                print(f"  + {member.name} ({szf})")
    proc.wait()
    fh.close()
    return n

if __name__ == "__main__":
    mode, url = sys.argv[1], sys.argv[2]
    dest = sys.argv[3] if len(sys.argv) > 3 else "/tmp/pkg.deb"
    fetch(url, dest)
    extract(dest, mode if mode.startswith("/") else os.getcwd(), want_exec=(mode == "EXEC"))
