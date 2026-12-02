import struct
def r8(b):
    s=-1 if b[0]&0x80 else 1; e=(b[0]&0x7f)-64; m=int.from_bytes(b[1:8],'big')/2**56; return s*m*16**e
def read(p):
    d=open(p,'rb').read(); i=0; cells={}; cur=None; el=None; dbu=0.001
    while i+4<=len(d):
        n,rt,dt=struct.unpack('>HBB',d[i:i+4]); b=d[i+4:i+n]; i+=n
        if n<4: break
        if rt==0x03: dbu=r8(b[8:16])*1e6
        elif rt==0x06: cur=b.rstrip(b'\0').decode(); cells[cur]={'shapes':[],'refs':[],'texts':[]}
        elif rt in (0x08,0x09,0x2D): el={'k':'poly'}     # boundary/path/box
        elif rt==0x0A: el={'k':'sref','ang':0,'mir':False}
        elif rt==0x0C: el={'k':'text','ang':0,'mir':False}
        elif rt==0x0B: el={'k':'aref','ang':0,'mir':False}
        elif rt==0x0D: el['l']=struct.unpack('>h',b)[0]
        elif rt in (0x0E,0x16,0x2E): el['dt']=struct.unpack('>h',b)[0]
        elif rt==0x0F: el['w']=struct.unpack('>i',b)[0]*dbu
        elif rt==0x12: el['name']=b.rstrip(b'\0').decode()
        elif rt==0x1A: el['mir']=bool(struct.unpack('>H',b)[0]&0x8000)
        elif rt==0x1C: el['ang']=r8(b)
        elif rt==0x19: el['s']=b.rstrip(b'\0').decode()
        elif rt==0x10:
            xy=struct.unpack('>%di'%(len(b)//4),b); el['xy']=[(xy[k]*dbu,xy[k+1]*dbu) for k in range(0,len(xy),2)]
        elif rt==0x11:
            c=cells[cur]
            if el['k']=='poly': c['shapes'].append(el)
            elif el['k'] in('sref','aref'): c['refs'].append(el)
            elif el['k']=='text': c['texts'].append(el)
            el=None
    return cells
def tf(pt,ref):
    x,y=pt
    if ref['mir']: y=-y
    a=round(ref['ang'])%360
    x,y={0:(x,y),90:(-y,x),180:(-x,-y),270:(y,-x)}[a]
    ox,oy=ref['xy'][0]; return (x+ox,y+oy)
def bbox(pts):
    xs=[p[0] for p in pts]; ys=[p[1] for p in pts]; return (min(xs),min(ys),max(xs),max(ys))


# ---------------- minimal GDSII writer (rectangles only) ----------------
def _rec(rt, dt, data=b''):
    return struct.pack('>HBB', 4 + len(data), rt, dt) + data
def _r8(v):
    if v == 0: return b'\0' * 8
    s = 0x80 if v < 0 else 0; v = abs(v); e = 64
    while v >= 1: v /= 16; e += 1
    while v < 1 / 16: v *= 16; e -= 1
    return bytes([s | e]) + int(v * 2**56).to_bytes(7, 'big')
def _str(s):
    b = s.encode(); return b + (b'\0' if len(b) % 2 else b'')
def write_rects(path, cell, rects, dbu=0.001, lib='PADROUTE'):
    """rects: list of (layer, datatype, x0, y0, x1, y1) in um."""
    ts = struct.pack('>12h', *([2026, 1, 1, 0, 0, 0] * 2))
    out = [_rec(0x00, 0x02, struct.pack('>h', 600)), _rec(0x01, 0x02, ts),
           _rec(0x02, 0x06, _str(lib)), _rec(0x03, 0x05, _r8(dbu) + _r8(dbu * 1e-6)),
           _rec(0x05, 0x02, ts), _rec(0x06, 0x06, _str(cell))]
    for (l, d, x0, y0, x1, y1) in rects:
        q = [int(round(v / dbu)) for v in (x0, y0, x1, y1)]
        xy = [q[0], q[1], q[2], q[1], q[2], q[3], q[0], q[3], q[0], q[1]]
        out += [_rec(0x08, 0x00), _rec(0x0D, 0x02, struct.pack('>h', l)), _rec(0x0E, 0x02, struct.pack('>h', d)),
                _rec(0x10, 0x03, struct.pack('>10i', *xy)), _rec(0x11, 0x00)]
    out += [_rec(0x07, 0x00), _rec(0x04, 0x00)]
    open(path, 'wb').write(b''.join(out))
