import os, sys, re
d = sys.argv[1] if len(sys.argv) > 1 else "/usr/local/tmp/tarn"
n = 0
for f in os.listdir(d):
    if not re.match(r"^lib.*\.so\.[0-9]", f):
        continue
    full = os.path.join(d, f)
    if os.path.islink(full):
        continue
    parts = f.split(".so.")
    if len(parts) != 2:
        continue
    vers = parts[1].split(".")
    # create links for every truncation: .so.0.13.0 -> .so.0.13, .so.0
    for k in range(len(vers) - 1, 0, -1):
        link = parts[0] + ".so." + ".".join(vers[:k])
        lp = os.path.join(d, link)
        if not os.path.lexists(lp):
            os.symlink(f, lp)
            n += 1
print(f"soname links created: {n}")
