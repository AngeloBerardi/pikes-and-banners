#!/usr/bin/env python3
"""Everything a man holds, wears and stands on, in EVERY frame of every movement: does a solid thing pass through
another? (clash.py looks at the seams of the clothes in a few frames; this one at weapon, shield, scabbard, arms,
legs, head, skirts, cloak, mount and ground in all of them.)
  python3 tools/men/check/solid.py /tmp/figures [--kinds a,b] [--sets sword,pole] [--slots actA] [--level 1] [--top 60]
Only what can be seen from some side counts. Prints how many poses have something through something else, then the worst: set, movement, pair, share of its frames, where."""
import sys, os, json, argparse, collections, multiprocessing as mp, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import clash as C
REG={'head':(4,5),'chest':(2,3,6,10),'hips':(0,1),'uarm_l':(7,),'fore_l':(8,),'hand_l':(9,),'uarm_r':(11,),'fore_r':(12,),'hand_r':(13,),'thigh_l':(14,),'shin_l':(15,16,17),'thigh_r':(18,),'shin_r':(19,20,21),'WEAPON':(22,24),'SHIELD':(23,),'arrow':(25,),'skirt':tuple(range(26,34)),'cloak':(34,35),'scabbard':(36,)}
NAMES=list(REG)+['dark','mount'];          # dark: the shade that closes a skirt from below; the legs come out of it
OF=np.zeros(64,np.int32)
for i,(k,v) in enumerate(REG.items()):
    for b in v: OF[b]=i
# neighbours: they grow out of one another
NEAR='head-chest chest-hips chest-uarm_l chest-uarm_r uarm_l-fore_l uarm_r-fore_r fore_l-hand_l fore_r-hand_r hips-thigh_l hips-thigh_r thigh_l-shin_l thigh_r-shin_r thigh_l-thigh_r hips-skirt chest-skirt chest-cloak head-cloak hips-cloak uarm_l-cloak uarm_r-cloak hips-scabbard WEAPON-hand_r WEAPON-hand_l SHIELD-hand_l WEAPON-arrow arrow-SHIELD arrow-hand_r arrow-hand_l arrow-chest hips-mount thigh_l-mount thigh_r-mount skirt-mount'.split()
def allow(n):
    k=len(n); ok=np.ones((k,k),np.uint8); np.fill_diagonal(ok,0)
    for q in NEAR: a,b=(n.index(x) for x in q.split('-')); ok[a,b]=ok[b,a]=0
    d=n.index('dark'); ok[d]=0; ok[:,d]=0; return ok
def regions(g):
    b=np.where(g.w<.5,g.b0,g.b1); r=OF[b]; r=np.where(g.men,r,len(NAMES)-1); t=r[g.T]; t=np.where(t[:,1]==t[:,2],t[:,1],t[:,0]).astype(np.int32); n=g.N[g.T].mean(1); t=np.where((g.b0[g.T[:,0]]==24)&(C.SETS[g.set] in('bow','horsebow'))&(t==NAMES.index('WEAPON')),NAMES.index('SHIELD'),t).astype(np.int32); t[(t==NAMES.index('skirt'))&(np.abs(n[:,1])>.9)&(g.P[g.T,1].mean(1)<.9)]=NAMES.index('dark'); return t
def seams(g,G):
    """the triangles that sit where one thing grows out of another (at rest): the top of the thigh in the skirts, the
    shoulder under a hood; there the crossing is a seam, not a clash"""
    c=g.P[g.T].mean(1); n=NAMES.index; up=np.zeros(len(G),bool)
    for m in 'lr': up|=(G==n('thigh_'+m))&(c[:,1]>.84); up|=(G==n('uarm_'+m))&(np.abs(c[:,0])<.27)
    up|=(G==n('skirt'))&(c[:,1]>.90); up|=(G==n('cloak'))&(c[:,1]>1.25); return up
SOFT={'head','chest','hips','uarm_l','uarm_r','thigh_l','thigh_r','skirt','cloak'}        # among these a seam is a seam
VIEWS=[(np.radians(a),np.radians(e)) for e,k in((10,6),(45,2)) for a in np.arange(k)*360/k+(0 if k==6 else 40)]
def seen(P,T,S,px=.008,tol=.006):
    """which of the segments can be seen from somewhere"""
    M=S.reshape(-1,2,3).mean(1); o=np.zeros(len(M),bool); used=np.unique(T); G0=np.zeros(len(T),np.int32)
    for az,el in VIEWS:
        Q=C.view(P,az,el,px); q=C.view(M,az,el,px); a=Q[used].min(0); a[2]=0; Q=np.ascontiguousarray(Q-a+[2,2,0],np.float32); q=q-a+[2,2,0]; w,h=(int(v)+4 for v in Q[used].max(0)[:2]); Z=np.empty(w*h,np.float32); I=np.empty(w*h,np.int32); L.draw(Q.ctypes.data_as(C.fp),T.ctypes.data_as(C.ip),G0.ctypes.data_as(C.ip),len(T),w,h,Z.ctypes.data_as(C.fp),I.ctypes.data_as(C.ip)); x=np.clip(q[:,0].astype(int),0,w-1); y=np.clip(q[:,1].astype(int),0,h-1); o|=q[:,2]<Z[y*w+x]+tol
    return o
def look(job):
    g,slots=job; G=regions(g); seam=seams(g,G); soft=np.array([x in SOFT for x in NAMES]); ok=allow(NAMES); out=[]; bow=C.SETS[g.set] in('bow','horsebow'); n=len(NAMES)
    foot=np.isin(g.b0[g.T],(16,17,20,21)).any(1)&g.men[g.T[:,0]]
    for sl in slots:
        i=C.SLOTS.index(sl); F=int(mv.card(g.set,i)[2])
        for f in range(0,F,STEP):
            P=g.posed(mv,i,f); fp32=np.ascontiguousarray(P,np.float32); T=np.ascontiguousarray(g.T,np.int32); mx=20000; o=np.zeros((mx,6),np.float32); pr=np.zeros((mx,2),np.int32)
            c=L.crossings(fp32.ctypes.data_as(C.fp),T.ctypes.data_as(C.ip),G.ctypes.data_as(C.ip),len(T),n,ok.ctypes.data_as(C.ctypes.c_char_p),o.ctypes.data_as(C.fp),pr.ctypes.data_as(C.ip),mx)
            here=collections.Counter(); c=int(c)
            if c:
                S=o[:c]; pt=pr[:c]; ln=np.linalg.norm(S[:,:3]-S[:,3:],axis=1)*100*~((seam[pt[:,0]]|seam[pt[:,1]])&soft[G[pt[:,0]]]&soft[G[pt[:,1]]])*(g.G[pt[:,0]]!=g.G[pt[:,1]]); ln=ln*~((foot[pt[:,0]]&~g.men[g.T[pt[:,1],0]])|(foot[pt[:,1]]&~g.men[g.T[pt[:,0],0]]))          # a foot is meant to be in its stirrup
                if ln.sum()>=LIM: ln=ln*seen(P,T,S)
                q=np.sort(G[pr[:c]],1)
                key=q[:,0]*n+q[:,1]; u,inv=np.unique(key,return_inverse=True); s=np.bincount(inv,ln)
                for k,v in zip(u,s):
                    a,b=NAMES[k//n],NAMES[k%n]
                    if bow and 'SHIELD' in(a,b) : a,b=('BOW' if x=='SHIELD' else x for x in(a,b))
                    if bow and 'BOW' in(a,b) and('hand_l' in(a,b)): continue
                    if v>=LIM: here[a+' x '+b]=v
            if 'mount' not in {NAMES[x] for x in np.unique(G)} or sl in('back','front'):
                y=P[g.T,1].min(1); m=np.full(n,9.); np.minimum.at(m,G,y)
                for k in range(n):
                    if NAMES[k]=='dark': continue
                    if m[k]<(-.03 if 'shin' in NAMES[k] else -.02) and m[k]<8: here['ground x '+NAMES[k]]=-m[k]*100
            out.append((sl,f,dict(here)))
    return g.name[:-2],g.set,out
LIM=6.; STEP=1
if __name__=='__main__':
    ap=argparse.ArgumentParser(); ap.add_argument('dir'); ap.add_argument('--kinds',default=''); ap.add_argument('--sets',default=''); ap.add_argument('--slots',default=','.join(C.SLOTS)); ap.add_argument('--level',type=int,default=1); ap.add_argument('--top',type=int,default=60); ap.add_argument('--step',type=int,default=1); ap.add_argument('--json',default=''); a=ap.parse_args(); mv,fs=C.load(a.dir); L=C.lib(); STEP=a.step
    kinds=set(filter(None,a.kinds.split(','))); sets=set(filter(None,a.sets.split(',')))
    fs=[g for g in fs if(g.name.endswith('.%d'%a.level) or(g.name.startswith('captain_') and g.name.endswith('.0'))) and(not kinds or g.name[:-2] in kinds) and(not sets or C.SETS[g.set] in sets)]
    acc={}; poses=0; bad=0; cm=0.; big=0; per=collections.Counter(); tot=collections.Counter(); bypair=collections.Counter(); bypose=collections.Counter()
    with mp.get_context('fork').Pool(os.cpu_count()) as pool:
        for k,st,out in pool.imap_unordered(look,[(g,a.slots.split(',')) for g in fs],1):
            for sl,f,here in out:
                poses+=1; bad+=bool(here); x=sum(v for p,v in here.items() if not p.startswith('ground')); cm+=x; big+=x>30; per[k]+=bool(here); tot[k]+=1; bypose[sl]+=bool(here); tot['/'+sl]+=1
                for p,v in here.items():
                    q=acc.setdefault((C.SETS[st],sl,p),[0,0,None,set()]); q[0]+=v; q[1]+=1; q[3].add(k); bypair[p]+=1
                    if q[2] is None or v>q[2][0]: q[2]=(v,k,f)
    print('poses %d, with something through something else: %d (%.0f%%); in sight %.1f cm a pose; more than 30 cm in %.0f%% of them'%(poses,bad,100*bad/max(poses,1),cm/max(poses,1),100*big/max(poses,1)))
    print('by pair (%% of all poses): '+' | '.join('%s %.1f'%(p,100*v/poses) for p,v in bypair.most_common(40)))
    print('by movement (% of its poses): '+' | '.join('%s %.0f'%(s,100*bypose[s]/max(tot['/'+s],1)) for s in a.slots.split(',')))
    for (st,sl,p),q in sorted(acc.items(),key=lambda x:-x[1][0])[:a.top]: print('%-9s %-6s %-22s frames %5d  mean %4.0f cm  worst %4.0f  %s %s %d  (%d kinds)'%(st,sl,p,q[1],q[0]/q[1],q[2][0],q[2][1],sl,q[2][2],len(q[3])))
    print('by kind (%% of poses): '+', '.join('%s %.0f'%(k,100*per[k]/tot[k]) for k in sorted((x for x in tot if x[0]!='/'),key=lambda k:-per[k]/tot[k])))
