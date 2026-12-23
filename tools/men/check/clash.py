#!/usr/bin/env python3
"""Looks for what goes through what: every soldier, every movement, every pair of parts.
  godot --headless --path . --script res://tools/men/check/export_figures.gd -- /tmp/figures
  python3 tools/men/check/clash.py /tmp/figures [--kinds a,b] [--level 0] [--frames 4] [--pairs] [--show OUT.png kind slot frame]
A crossing counts when it can be seen from outside: centimetres of visible line where two parts meet."""
import sys, os, json, ctypes, subprocess, argparse, numpy as np, collections
HERE=os.path.dirname(os.path.abspath(__file__)); SLOTS=['ready','ease','walk','run','actA','actB','actC','hit','down','brace','cheer','panic','back','front','slump','spare']
SETS=['sword','spear','pike','pole','great','bow','gun','throw','pipe','plain','lancer','rider','horsebow','horsegun']
fp=ctypes.POINTER(ctypes.c_float); ip=ctypes.POINTER(ctypes.c_int); _so=None
def lib():
    global _so
    if _so is None:
        p='/tmp/men_clash.so'; subprocess.check_call(['gcc','-O3','-march=native','-ffast-math','-shared','-fPIC',HERE+'/clash.c','-o',p,'-lm']); _so=ctypes.CDLL(p)
    return _so
class Moves:
    def __init__(s,path):
        b=open(path,'rb').read(); w,h=np.frombuffer(b[:8],'<u4'); s.t=np.frombuffer(b[8:],'<f4').reshape(h,w,4).astype(float); s.nb=NB; s.rest=s.t[15,:s.nb,:3]
    def card(s,st,sl): return s.t[st,sl]
    def bones(s,st,sl,f):
        x,y,F,_=s.t[st,sl]; r=s.t[int(y)+int(f)%int(F),int(x):int(x)+s.nb*2].reshape(s.nb,2,4); q=r[:,0]; n=np.linalg.norm(q,axis=1,keepdims=True); assert n.min()>.5,'empty frame: %s %s %d'%(SETS[st],SLOTS[sl],f); q=q/n; X,Y,Z,W=q.T
        R=np.stack([1-2*(Y*Y+Z*Z),2*(X*Y-Z*W),2*(X*Z+Y*W),2*(X*Y+Z*W),1-2*(X*X+Z*Z),2*(Y*Z-X*W),2*(X*Z-Y*W),2*(Y*Z+X*W),1-2*(X*X+Y*Y)],1).reshape(-1,3,3); t=r[:,1,:3].copy()
        for b,up in((22,13),(23,9 if st in(5,12) else 8)): t[b]=R[up]@(t[b]-s.rest[up])+t[up]; R[b]=R[up]@R[b]          # carried by the hand, by the forearm
        return R,t
NB=37
class Figure:
    def __init__(s,d,e):
        s.name=e['name']; n,m=e['verts'],e['idx']; b=open('%s/%s.bin'%(d,s.name),'rb').read(); a=np.frombuffer(b[:n*40],'<f4').astype(float); s.P=a[:n*3].reshape(n,3); s.N=a[n*3:n*6].reshape(n,3); s.U=a[n*6:n*8].reshape(n,2); s.R=a[n*8:n*10].reshape(n,2); s.T=np.frombuffer(b[n*40:],'<i4').reshape(-1,3).copy(); s.set=int(e['set'])
        s.men=s.U[:,0]>1.5; pr=(s.R[:,0]+.1).astype(int); s.b0=pr%64; s.b1=pr//64; s.lift=np.floor(s.R[:,1]+.0005); s.w=np.clip(s.R[:,1]-s.lift,0,1); s.b0[~s.men]=0; s.b1[~s.men]=0
        # parts: what is put on by name; what is carried goes by the bone that carries it
        lab=np.full(len(s.T),'mount',object); mk=e['marks']
        for i,(nm,at) in enumerate(mk): lab[int(at)//3:(int(mk[i+1][1])//3 if i+1<len(mk) else len(s.T))]=nm
        hand={22:'WEAPON',23:'OFF',24:'WEAPON',25:'ARROW'}
        g=s.b0[s.T[:,0]]; g1=s.b0[s.T].max(1); m=s.men[s.T[:,0]]
        for b,nm in hand.items(): lab[(g1==b)&m]=nm
        lab[~m]='mount'; s.names,s.G=np.unique(lab.astype(str),return_inverse=True); s.G=s.G.astype(np.int32); s.T=s.T.astype(np.int32)
    def posed(s,mv,sl,f):
        R,t=mv.bones(s.set,sl,f); J=mv.rest; a=np.einsum('nij,nj->ni',R[s.b0],s.P-J[s.b0])+t[s.b0]; b=np.einsum('nij,nj->ni',R[s.b1],s.P-J[s.b1])+t[s.b1]; v=a*(1-s.w[:,None])+b*s.w[:,None]; v[:,1]+=np.mod(s.lift,128)*.02; v[:,2]-=np.floor(s.lift/128)*.06; return np.where(s.men[:,None],v,s.P)
# what is open by nature: cloths seen from within
OPEN={'cloak','cape','skirt','skirt_long','skirt_mail','overskirt','kilt','kilt_under','robe','faulds','tassets','mount','OFF','WEAPON','@spine_02','cape_tied'}
VIEWS=[(np.radians(a),np.radians(e)) for e,k in((12,8),(48,4)) for a in np.arange(k)*360/k+(0 if k==8 else 45)]
def view(P,az,el,px=.004,c=None):
    f=np.array([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)]); r=np.cross([0,1,0],f); r/=np.linalg.norm(r); u=np.cross(f,r); x=P@r/px; y=-(P@u)/px; z=-(P@f); return np.stack([x,y,z],1)
# pairs that are meant to touch: the hand on what it holds, hair and beard on the head
MEANT=[({'WEAPON','OFF','ARROW'},{'hands','hands_f','gauntlets','WEAPON'}),({'ARROW'},{'@spine_03','OFF'}),({'bare'},{'head','head_f','hands'}),({'head','head_f'},{'hair','hair_f','bob','long','tail','braid','curls','bob_f','long_f','tail_f','braid_f','curls_f','beard','beard_full','beard_long','goatee','moustache'})]
def allowed(names):
    n=len(names); ok=np.ones((n,n),np.uint8); np.fill_diagonal(ok,0)
    for i,a in enumerate(names):
        for j,b in enumerate(names):
            if any((a in x and b in y) or (a in y and b in x) for x,y in MEANT): ok[i,j]=0
    return ok
def clash(P,T,G,names,ok=None,views=VIEWS,px=.004,tol=.006,inside=None):
    """segments (n,2,3), their pair of parts, and in how many views each is seen"""
    L=lib(); ok=allowed(names) if ok is None else ok; P=np.ascontiguousarray(P,np.float32); T=np.ascontiguousarray(T,np.int32); G=np.ascontiguousarray(G,np.int32); mx=60000; out=np.zeros((mx,6),np.float32); pr=np.zeros((mx,2),np.int32)
    n=L.crossings(P.ctypes.data_as(fp),T.ctypes.data_as(ip),G.ctypes.data_as(ip),len(T),len(names),ok.ctypes.data_as(ctypes.c_char_p),out.ctypes.data_as(fp),pr.ctypes.data_as(ip),mx); S=out[:n].reshape(-1,2,3); pr=pr[:n]
    seen=np.zeros(n,int); back=np.zeros(len(names)) if inside is None else inside
    if n:
        M=S.mean(1); used=np.unique(T); lo=None
        for az,el in views:
            Q=view(P,az,el,px); q=view(M,az,el,px); o=Q[used].min(0); o[2]=0; Q=np.ascontiguousarray(Q-o+[2,2,0],np.float32); q=q-o+[2,2,0]; w,h=(int(v)+4 for v in Q[used].max(0)[:2]); Z=np.empty(w*h,np.float32); I=np.empty(w*h,np.int32); L.draw(Q.ctypes.data_as(fp),T.ctypes.data_as(ip),G.ctypes.data_as(ip),len(T),w,h,Z.ctypes.data_as(fp),I.ctypes.data_as(ip)); x=np.clip(q[:,0].astype(int),0,w-1); y=np.clip(q[:,1].astype(int),0,h-1); seen+=q[:,2]<Z[y*w+x]+tol
            b=I[I>=len(T)]-len(T); back+=np.bincount(G[b],minlength=len(names))*(px*100)**2/len(views)
    return S,G[pr],seen
def picture(P,T,G,names,cr,path,views=((0.35,.1),(2.2,.1),(3.6,.1),(5.2,.1)),px=.0028,col=None):
    import cv2; L=lib(); S,pr,seen=cr; P=np.ascontiguousarray(P,np.float32); T=np.ascontiguousarray(T,np.int32); out=[]; rs=np.random.RandomState(4); pal=(rs.rand(len(names),3)*150+80); n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); n=-n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
    for az,el in views:
        Q=view(P,az,el,px); used=np.unique(T); o=Q[used].min(0); o[2]=0; o[:2]-=6; q=np.ascontiguousarray(Q-o,np.float32); w,h=(int(v)+8 for v in q[used].max(0)[:2]); Z=np.empty(w*h,np.float32); I=np.empty(w*h,np.int32); L.draw(q.ctypes.data_as(fp),T.ctypes.data_as(ip),G.ctypes.data_as(ip),len(T),w,h,Z.ctypes.data_as(fp),I.ctypes.data_as(ip)); f=np.array([np.sin(az+.5)*.7,.6,np.cos(az+.5)*.7]); im=np.full((h*w,3),245.); k=I>=0; bk=I>=len(T); I=np.where(bk,I-len(T),I); im[k]=pal[G[I[k]]]*(np.where(bk[k],.42,.55+.45*np.clip(n[I[k]]@f,-.2,1)))[:,None]; im=im.reshape(h,w,3).astype('u1').copy()
        for (a,b),ok in zip(S,seen):
            if not ok: continue
            m=view(np.stack([a,b]),az,el,px)-o; c=m.mean(0); x,y=int(c[0]),int(c[1])
            if 0<=x<w and 0<=y<h and c[2]<Z[y*w+x]+.006: cv2.line(im,(int(m[0][0]),int(m[0][1])),(int(m[1][0]),int(m[1][1])),(0,0,255),2)
        out.append(im)
    H=max(i.shape[0] for i in out); im=np.concatenate([np.pad(i,((H-i.shape[0],0),(4,4),(0,0)),constant_values=245) for i in out],1)
    if path: cv2.imwrite(path,im)
    return im
JOB=None
class Job:
    """what the workers do: they are forks, so the figures need not travel"""
    def __init__(s,f,l): global JOB; JOB=(f,l)
    def __call__(s,i): return JOB[0](JOB[1][i])
def load(d): return Moves(d+'/moves.bin'),[Figure(d,e) for e in json.load(open(d+'/figures.json'))]
if __name__=='__main__':
    ap=argparse.ArgumentParser(); ap.add_argument('dir'); ap.add_argument('--kinds',default=''); ap.add_argument('--level',type=int,default=0); ap.add_argument('--frames',type=int,default=3); ap.add_argument('--slots',default='ready,ease,walk,run,actA,actB,actC,hit,brace,cheer,panic'); ap.add_argument('--top',type=int,default=60); ap.add_argument('--show',nargs=4); a=ap.parse_args(); mv,fs=load(a.dir)
    if a.show:
        path,k,sl,f=a.show; g=[x for x in fs if x.name=='%s.%d'%(k,a.level)][0]; P=g.posed(mv,SLOTS.index(sl),int(f)); cr=clash(P,g.T,g.G,g.names); picture(P,g.T,g.G,g.names,cr,path); sys.exit()
    want=set(a.kinds.split(',')) if a.kinds else None; fs=[g for g in fs if g.name.endswith('.%d'%a.level) and (not want or g.name[:-2] in want)]
    def look(g):
        k=g.name[:-2]; pairs=collections.Counter(); holes=collections.Counter(); worst={}; n=0; L=[]
        for sl in a.slots.split(','):
            i=SLOTS.index(sl); F=int(mv.card(g.set,i)[2])
            for f in sorted({int(x) for x in np.linspace(0,F-1,a.frames+2)[1:-1]}):
                try: P=g.posed(mv,i,f)
                except AssertionError as e: L.append(str(e)); continue
                ins=np.zeros(len(g.names)); S,pr,seen=clash(P,g.T,g.G,g.names,inside=ins); ln=np.linalg.norm(S[:,0]-S[:,1],axis=1)*100*(seen>0); n+=1; here=collections.Counter()
                for (x,y),v in zip(pr,ln): here[tuple(sorted((g.names[x],g.names[y])))]+=v
                for i_,v in enumerate(ins):
                    if v>.5 and g.names[i_] not in OPEN: holes[g.names[i_]]+=v; w_=worst.get('in '+g.names[i_],(0,)); worst['in '+g.names[i_]]=max(w_,(v,k,sl,f),key=lambda x:x[0])
                for q,v in here.items():
                    pairs[q]+=v
                    if v>worst.get(q,(0,))[0]: worst[q]=(v,k,sl,f)
        return k,pairs,worst,n,L,holes
    lib(); import multiprocessing as mp; pairs=collections.Counter(); holes=collections.Counter(); worst={}; per={}; np_=0
    job=Job(look,fs)
    with mp.get_context('fork').Pool(os.cpu_count()) as pool:
        for k,p,w,n,L,h in pool.map(job,range(len(fs)),1):
            pairs.update(p); holes.update(h); np_+=n; per[k]=sum(p.values())/max(n,1); [print(x) for x in L]
            for q,v in w.items():
                if v[0]>worst.get(q,(0,))[0]: worst[q]=v
    print('poses',np_,'| visible crossings, cm per pose: %.0f'%(sum(pairs.values())/max(np_,1)))
    for q,v in pairs.most_common(a.top): print('%8.1f  %-28s worst %5.0f cm  %s %s %d'%(v/np_,' x '.join(q),*worst.get(q,(0,'','',0))))
    print('insides in sight, cm2 per pose: %.1f'%(sum(holes.values())/max(np_,1)),' | '.join('%s %.1f (%.0f %s %s %d)'%(n,v/np_,*worst['in '+n]) for n,v in holes.most_common(14)))
    print('by kind:',', '.join('%s %.0f'%(k,v) for k,v in sorted(per.items(),key=lambda x:-x[1])))
