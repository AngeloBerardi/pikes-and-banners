"""Mesh helpers: cutting along a line, smoothing, swelling into clothes, thinning, light in the hollows."""
import numpy as np, ctypes, os, subprocess
from scipy.spatial import cKDTree
import scipy.sparse as sp
HERE=os.path.dirname(os.path.abspath(__file__))
def normals(P,T):
    n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P)
    for k in range(3): np.add.at(N,T[:,k],n)
    return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
class Part:
    """points, triangles, the slot of each point (which colour it takes), bone weights, flutter"""
    def __init__(s,P,T,W,slot=0,flap=None,N=None,shade=None):
        s.P=np.asarray(P,float); s.T=np.asarray(T,int).reshape(-1,3); s.W=np.asarray(W,float); n=len(s.P)
        s.slot=np.full(n,slot,int) if np.isscalar(slot) else np.asarray(slot,int); s.flap=np.zeros(n) if flap is None else np.asarray(flap,float); s.N=N; s.shade=np.ones(n) if shade is None else np.asarray(shade,float)
    def tidy(s):
        u=np.unique(s.T); m=np.full(len(s.P),-1); m[u]=np.arange(len(u)); return Part(s.P[u],m[s.T],s.W[u],s.slot[u],s.flap[u],None if s.N is None else s.N[u],s.shade[u])
    def copy(s): return Part(s.P.copy(),s.T.copy(),s.W.copy(),s.slot.copy(),s.flap.copy(),None if s.N is None else s.N.copy(),s.shade.copy())
    def __add__(s,o):
        k=len(s.P); a=s.normal(); b=o.normal(); return Part(np.vstack([s.P,o.P]),np.vstack([s.T,o.T+k]),np.vstack([s.W,o.W]),np.concatenate([s.slot,o.slot]),np.concatenate([s.flap,o.flap]),np.vstack([a,b]),np.concatenate([s.shade,o.shade]))
    def normal(s): return s.N if s.N is not None else normals(s.P,s.T)
    def cut(s,k):
        """keeps what lies where k >= 0, with a clean edge along k = 0"""
        k=np.asarray(k,float).copy(); k[np.abs(k)<1e-6]=1e-6; P=[s.P];W=[s.W];sl=[s.slot];fl=[s.flap];sh=[s.shade];new={};cnt=[len(s.P)];T=[]; eP=[];eW=[];eS=[];eF=[];eH=[]
        def mid(a,b):
            q=(min(a,b),max(a,b))
            if q not in new:
                t=k[a]/(k[a]-k[b]); eP.append(s.P[a]*(1-t)+s.P[b]*t); eW.append(s.W[a]*(1-t)+s.W[b]*t); eS.append(s.slot[a] if k[a]>0 else s.slot[b]); eF.append(s.flap[a]*(1-t)+s.flap[b]*t); eH.append(s.shade[a]*(1-t)+s.shade[b]*t); new[q]=cnt[0]; cnt[0]+=1
            return new[q]
        pos=k[s.T]>0; c=pos.sum(1); T+=s.T[c==3].tolist()
        for t,p in zip(s.T[(c==1)|(c==2)],pos[(c==1)|(c==2)]):
            if p.sum()==1:
                i=int(np.argmax(p)); a,b,d=t[i],t[(i+1)%3],t[(i+2)%3]; T.append((a,mid(a,b),mid(a,d)))
            else:
                i=int(np.argmin(p)); a,b,d=t[i],t[(i+1)%3],t[(i+2)%3]; x,y=mid(a,b),mid(a,d); T+=[(x,b,d),(x,d,y)]
        z=lambda a,e:np.concatenate([a,np.array(e).reshape((-1,)+a.shape[1:])]) if e else a
        return Part(z(s.P,eP),np.array(T,int),z(s.W,eW),z(s.slot,eS),z(s.flap,eF),None,z(s.shade,eH)).tidy()
    def edges(s):
        e=np.vstack([s.T[:,[0,1]],s.T[:,[1,2]],s.T[:,[2,0]]]); q=np.sort(e,1); u,i,c=np.unique(q,axis=0,return_index=True,return_counts=True); return e[i[c==1]]
    def adj(s):
        e=np.vstack([s.T[:,[0,1]],s.T[:,[1,2]],s.T[:,[2,0]]]); n=len(s.P); A=sp.coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr(); A.data[:]=1; return A
    def smooth(s,it=10,lam=.5,keep=None,back=0.):
        """keep: 0 free .. 1 fixed, per point; the rim only slides along itself"""
        A=s.adj(); n=len(s.P); b=s.edges(); rim=np.zeros(n,bool); rim[b]=True; R=sp.coo_matrix((np.ones(len(b)*2),(np.r_[b[:,0],b[:,1]],np.r_[b[:,1],b[:,0]])),(n,n)).tocsr()
        I=~rim; d=np.asarray(A.sum(1)).ravel(); D=sp.diags(np.where(I,1/np.maximum(d,1),0)); dr=np.asarray(R.sum(1)).ravel(); Dr=sp.diags(np.where(rim,1/np.maximum(dr,1),0)); L=D@A+Dr@R; k=lam*(1-(0 if keep is None else np.asarray(keep)))[...,None] if keep is not None else lam
        for _ in range(it):
            s.P=s.P+(L@s.P-s.P)*k
            if back: s.P=s.P-(L@s.P-s.P)*k*back      # gives back what smoothing shrinks
        s.N=None; return s
    def swell(s,t):
        s.P=s.P+normals(s.P,s.T)*np.broadcast_to(np.asarray(t,float),(len(s.P),))[:,None]; s.N=None; return s
    def lip(s,deep=.014,slot=None,shade=.55,which=None):
        """turns the open edges inward, so cloth and plate have a thickness"""
        e=s.edges()
        if which is not None: e=e[which(s.P[e].mean(1))]
        if len(e)==0: return s
        N=s.normal(); u=np.unique(e); m={v:len(s.P)+i for i,v in enumerate(u)}; m2={v:len(s.P)+len(u)+i for i,v in enumerate(u)}
        t=[(m[a],m2[b],m[b]) for a,b in e]+[(m[a],m2[a],m2[b]) for a,b in e]
        # the turned edge has its own points: its light is another
        In=-N[u]; q=Part(np.vstack([s.P,s.P[u],s.P[u]+In*deep]),np.vstack([s.T,np.array(t)]),np.vstack([s.W,s.W[u],s.W[u]]),np.r_[s.slot,s.slot[u] if slot is None else np.full(len(u),slot),s.slot[u] if slot is None else np.full(len(u),slot)],np.r_[s.flap,s.flap[u],s.flap[u]],None,np.r_[s.shade,s.shade[u]*(shade+1)/2,s.shade[u]*shade])
        n2=normals(q.P,q.T); q.N=np.vstack([N,n2[len(s.P):]]); return q
    def by_slot(s):
        """parts of different colour come apart, so a border stays sharp when points are few"""
        t=s.slot[s.T]; k=np.where(t[:,1]==t[:,2],t[:,1],t[:,0]); N=s.normal(); o=None
        for q in np.unique(k):
            p=Part(s.P,s.T[k==q],s.W,int(q),s.flap,N,s.shade).tidy(); o=p if o is None else o+p
        return o
    def thin(s,target):
        """fewer triangles, the light of the fine one"""
        if len(s.T)<=target: return s.by_slot() if len(np.unique(s.slot))>1 else s.copy()
        if len(np.unique(s.slot))>1:
            o=None; q=s.by_slot(); ids=np.unique(q.slot); n=np.array([(q.slot[q.T[:,0]]==i).sum() for i in ids]); w=np.sqrt(n); w=w/w.sum()
            for i,share in zip(ids,w):
                p=Part(q.P,q.T[q.slot[q.T[:,0]]==i],q.W,q.slot,q.flap,q.N,q.shade).tidy(); p=p.thin(max(4,int(target*(.35*share+.65*len(p.T)/len(q.T))))); o=p if o is None else o+p
            return o
        import bpy
        # an edge and its turn-in share their points: thinned together, they stay one line
        _,one,to=np.unique(np.round(s.P,6),axis=0,return_index=True,return_inverse=True); T0=to.ravel()[s.T]; T0=T0[(T0[:,0]!=T0[:,1])&(T0[:,1]!=T0[:,2])&(T0[:,2]!=T0[:,0])]
        me=bpy.data.meshes.new('t'); me.from_pydata(s.P[one].tolist(),[],T0.tolist()); me.update(); ob=bpy.data.objects.new('t',me); bpy.context.scene.collection.objects.link(ob)
        md=ob.modifiers.new('d','DECIMATE'); md.ratio=target/len(s.T); md.use_collapse_triangulate=True
        dg=bpy.context.evaluated_depsgraph_get(); ev=ob.evaluated_get(dg); m2=ev.to_mesh(); m2.calc_loop_triangles(); P=np.array([v.co[:] for v in m2.vertices]).reshape(-1,3); T=np.array([t.vertices[:] for t in m2.loop_triangles],int); ev.to_mesh_clear(); bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
        N=s.normal(); fn=normals(P,T); tr=cKDTree(s.P); d,i=tr.query(P,k=6); w=1/(d+1e-4)**2
        # never borrow light from the other side of a fold
        w*=np.maximum((N[i]*fn[:,None]).sum(2),0)+1e-3; w/=w.sum(1,keepdims=True); n=(N[i]*w[...,None]).sum(1); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9); j=i[np.arange(len(P)),w.argmax(1)]
        return Part(P,T,(s.W[i]*w[...,None]).sum(1),s.slot[j],(s.flap[i]*w).sum(1),n,(s.shade[i]*w).sum(1))
def grid(rows,W,slot=0,flap=None,closed=True,flip=False):
    """rings of points sewn into a sheet: rows[r][c]"""
    R=np.asarray(rows,float); r,c=R.shape[:2]; i=np.arange(r*c).reshape(r,c); T=[]
    for a in range(r-1):
        for b in range(c if closed else c-1):
            d=(b+1)%c; q=[(i[a,b],i[a,d],i[a+1,b]),(i[a,d],i[a+1,d],i[a+1,b])]; T+=[t[::-1] for t in q] if flip else q
    W=np.asarray(W,float).reshape(r*c,-1); return Part(R.reshape(-1,3),T,W,slot if np.isscalar(slot) else np.asarray(slot).ravel(),None if flap is None else np.asarray(flap).ravel())
_so=None
def _lib():
    global _so
    if _so is None:
        p='/tmp/men_vis.so'; subprocess.check_call(['gcc','-O3','-march=native','-ffast-math','-shared','-fPIC',os.path.join(HERE,'vis.c'),'-o',p,'-lm']); _so=ctypes.CDLL(p)
    return _so
def dirs(n,up=-1.):
    k=np.arange(n)+.5; y=1-(1-up)*k/n; a=k*2.399963; r=np.sqrt(1-y*y); return np.stack([r*np.cos(a),y,r*np.sin(a)],1)
def _depth(P,T,f,R=640):
    r=np.cross([0.13,1,.07],f); r/=np.linalg.norm(r); u=np.cross(f,r); lo=np.array([(P@r).min(),(P@u).min()]); hi=np.array([(P@r).max(),(P@u).max()]); sc=(R-4)/max(hi-lo); fl=ctypes.POINTER(ctypes.c_float)
    S=np.ascontiguousarray(np.stack([(P@r-lo[0])*sc+2,(P@u-lo[1])*sc+2,-(P@f)],1),np.float32); Z=np.full(R*R,1e9,np.float32); I=np.full(R*R,-1,np.int32); t=np.ascontiguousarray(T,np.int32)
    _lib().depth(len(t),t.ctypes.data_as(ctypes.POINTER(ctypes.c_int)),S.ctypes.data_as(fl),R,R,Z.ctypes.data_as(fl),I.ctypes.data_as(ctypes.POINTER(ctypes.c_int))); return Z,I,lambda Q:((Q@r-lo[0])*sc+2,(Q@u-lo[1])*sc+2,-(Q@f))
def seen(P,T,n=60):
    """triangles that can be seen from outside"""
    v=np.zeros(len(T),bool)
    for f in dirs(n): I=_depth(P,T,f)[1]; v[np.unique(I[I>=0])]=True
    return v
def hollows(P,N,occ,n=80,far=.004,R=640):
    """how much sky each point sees among the triangles of occ (P,T): 0..1"""
    s=np.zeros(len(P)); w=np.zeros(len(P))
    for f in dirs(n,-.6):
        c=N@f; k=c>.05
        if not k.any(): continue
        Z,_,pr=_depth(occ[0],occ[1],f,R); x,y,z=pr(P[k]+N[k]*.006); xi=np.clip(x.astype(int),0,R-1); yi=np.clip(y.astype(int),0,R-1); g=c[k]*(1.0+.5*f[1]); s[k]+=g*(z<Z[yi*R+xi]+far); w[k]+=g
    return s/np.maximum(w,1e-6)
