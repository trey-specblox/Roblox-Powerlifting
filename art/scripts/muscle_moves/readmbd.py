import base64, glob, struct, sys, numpy as np
def read(folder):
    s = "".join(open(f).read() for f in sorted(glob.glob(folder + "/c*.txt")))
    b = base64.b64decode(s); assert b[:4] == b"MBD2"
    np_, nj = struct.unpack_from("<HB", b, 4); p = 7; J = {}
    for _ in range(nj):
        L = b[p]; n = b[p+1:p+1+L].decode(); J[n] = struct.unpack_from("<3f", b, p+1+L); p += 1+L+12
    root = struct.unpack_from("<3f", b, p); p += 12
    KC = {0:27,1:5,2:3,3:1,4:4}; parts = {}
    for _ in range(np_):
        L = b[p]; n = b[p+1:p+1+L].decode(); p += 1+L
        kind, nv, nt = struct.unpack_from("<BII", b, p); org = struct.unpack_from("<3f", b, p+9); p += 21
        if kind == 3: p += 12
        if kind == 4: p += 48
        T = np.frombuffer(b, "<u2", nt*3, p).reshape(-1,3); p += nt*6
        keys = []
        for k in range(KC[kind]):
            q = np.frombuffer(b, "<i2", nv*3, p).reshape(-1,3)/2000.0 + np.array(org); p += nv*6
            nn = np.frombuffer(b, "i1", nv*3, p).reshape(-1,3)/127.0; p += nv*3
            keys.append((q, nn))
        parts[n] = dict(kind=kind, nv=nv, T=T, org=org, keys=keys)
    assert p == len(b)
    return J, root, parts
if __name__ == "__main__":
    J, root, parts = read(sys.argv[1])
    for n, d in parts.items(): print(n, d["kind"], d["nv"])
    print(J)
