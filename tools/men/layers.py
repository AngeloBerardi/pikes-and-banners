"""Which part lies under which. Each point of a part carries one bit per part able to hide it, so when a
man is dressed (Men.tuck) what is hidden is left out and the edges that go under turn inward: nothing
that lies below can show through, however he bends. Worked out on the resting body."""
import numpy as np
# from the skin outward; a part can be hidden only by one that lies farther out
RANK={'hands':0,'hands_f':0,'head':0,'head_f':0,'shins':0,'forearms':.2,'bare':.5,
 'hair':.6,'hair_f':.6,'bob':.6,'bob_f':.6,'long':.6,'long_f':.6,'tail':.6,'tail_f':.6,'braid':.6,'braid_f':.6,'curls':.6,'curls_f':.6,'moustache':.7,'goatee':.7,'beard':.7,'beard_full':.7,
 'hose_tight':1,'hose':1,'under':1,'sleeves_tight':1,'breeches':2,'trousers':2,'trousers_in':2,'shoes':2.5,'boots_low':3,'boots':4,'greaves':4,'legplate':4,
 'sleeves':2,'sleeves_f':2,'sleeves_wide':2,'sleeves_puff':2,'sleeves_half':3,'bracers':3.5,'vambraces':4,'armplate':4,'gauntlets':5,
 'trunk':2.5,'trunk_f':2.5,'yoke':3.2,'padded':3.3,'coif':1.8,'tabard':4,'scales':4,'cuirass':5,'hood':5.5,'scarf':5.9,'cloak':5.2,'cape':5.2,'cape_tied':5.2,'fur':5.8,'spaulders':6,'pauldrons':6,
 'skirt_mail':3,'kilt_under':3,'skirt':4,'skirt_ride':4,'skirt_long':4,'robe':4,'kilt':4,'overskirt':4.5,'faulds':5,'tassets':5.5,'belt':7,'belt_high':7}
HANGS={'skirt_ride','skirt_mail','kilt_under','skirt','skirt_long','robe','kilt','overskirt','faulds'}     # hides whatever stands inside it
LEGS={'shins','hose_tight','hose','breeches','trousers','legplate','boots','greaves','under','bare'}
HELMS=['helm_'+h for h in('barbute','sallet','kettle','great','armet','morion','conical')]
for i,h in enumerate(HELMS): RANK[h]=5.7+i*1e-3
COVERS=[n for n in sorted(RANK,key=lambda n:(RANK[n],n)) if RANK[n]>=.2]
def trees(parts):
    from mathutils.bvhtree import BVHTree
    return {n:(BVHTree.FromPolygons(parts[n].P.tolist(),parts[n].T.tolist()),parts[n].P.min(0),parts[n].P.max(0)) for n in COVERS if n in parts}
def fill(q,tree):
    """after thinning, flat triangles cut the corners of a round shape: the points move out until they do not,
    so that a coarse cuirass still holds what the fine one held"""
    from mathutils import Vector as V
    for _ in range(2):
        T=q.T; N=q.normal(); fn=np.cross(q.P[T[:,1]]-q.P[T[:,0]],q.P[T[:,2]]-q.P[T[:,0]]); fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-12); up=np.zeros(len(q.P)); n=np.zeros(len(q.P))
        for w in((1/3,1/3,1/3),(.5,.5,0),(0,.5,.5),(.5,0,.5)):
            X=q.P[T[:,0]]*w[0]+q.P[T[:,1]]*w[1]+q.P[T[:,2]]*w[2]
            for i,x in enumerate(X):
                h=tree.find_nearest(V(x),.05)
                if h[0] is None or h[1].dot(V(fn[i]))<.3: continue
                d=min(max((h[0]-V(x)).dot(V(fn[i])),0.),.016)
                for k in range(3):
                    if w[k]>0: up[T[i,k]]+=d; n[T[i,k]]+=1
        q.P=q.P+N*(up/np.maximum(n,1)*.9)[:,None]
    return q
def masks(name,P,N,tr):
    """a 64 bit word per point"""
    from mathutils import Vector as V
    M=np.zeros(len(P),np.int64)
    if name not in RANK: return M
    a=np.arange(8)*np.pi/4; ring=[V((np.cos(t),0,np.sin(t))) for t in a]; lo,hi=P.min(0),P.max(0)
    for bit,c in enumerate(COVERS):
        if c not in tr or RANK[c]<=RANK[name] or (name[:-2]==c[:-2] and name[-2:]=='_f'): continue
        t,l,h=tr[c]; hang=c in HANGS or c in HELMS
        if (lo>h+.03).any() or (hi<l-.03).any(): continue
        near=((P>l-.05)&(P<h+.05)).all(1)
        for i in np.nonzero(near)[0]:
            p,n=P[i],N[i]; ok=True
            if hang:
                # shut in on every side, here and a little lower
                down=.10 if name in LEGS and c not in HELMS else .022
                for y in(0.,-down if c not in HELMS else -.018):
                    q=V((p[0],p[1]+y,p[2])) if c not in HELMS else V((p[0],p[1]+y,p[2])); r=.33 if c not in HELMS else .16
                    miss=sum(t.ray_cast(q-d*.012,d,r)[0] is None for d in ring)
                    if miss: ok=False; break
            if not hang or (c in HELMS and not ok):
                ok=True
                n=n/max(np.linalg.norm(n),1e-9); x=np.cross(n,[0,1.,0]) if abs(n[1])<.9 else np.cross(n,[1.,0,0]); x/=np.linalg.norm(x); z=np.cross(n,x)
                for u,v in((0,0),(1,0),(-1,0),(0,1),(0,-1)):
                    q=p+(x*u+z*v)*.013
                    if t.ray_cast(V(q-n*.020),V(n),.085)[0] is None: ok=False; break
            if ok: M[i]|=np.int64(1)<<np.int64(bit)
    return M
