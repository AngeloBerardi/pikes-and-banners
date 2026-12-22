import struct, json, numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class Glb:
    def __init__(s,p):
        d=open(p,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; s.j=json.loads(d[20:20+n]); s.b=d[20+n+8:]
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; t=CT[a['componentType']]; c=NC[a['type']]
        o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0); sz=np.dtype(t).itemsize*c
        if st and st!=sz: r=np.stack([np.frombuffer(s.b,t,c,o+k*st) for k in range(a['count'])])
        else: r=np.frombuffer(s.b,t,c*a['count'],o).reshape(-1,c)
        r=r.astype(np.float64) if t!=np.uint32 else r
        if a.get('normalized') and t in(np.int16,np.int8,np.uint8,np.uint16): r=np.maximum(r/np.iinfo(t).max,-1)
        return r
