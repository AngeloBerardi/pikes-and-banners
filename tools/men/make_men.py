#!/usr/bin/env python3
"""Builds the men: bodies, clothes, armour, hair (assets/models/men.res) and their movements
(assets/models/moves.res). Free sources, all CC0, to be fetched first (see README.md):
MakeHuman's base mesh and targets, Mesh2Motion's clips as plain .glb.
  python3 tools/men/make_men.py parts OUT.bin | moves OUT.bin"""
import sys, os, json, struct, time, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import body as B, parts as Pt, layers as La
from mesh import Part, hollows, normals
def bump(x,c,w): return np.exp(-((np.asarray(x,float)-c)/w)**2)
# name -> (how it is made, triangles near / middle / far / for portraits)
def table(m,f):
    ss=Pt.ss; quilt=lambda p:setattr(p,'P',p.P+normals(p.P,p.T)*(.0035*np.abs(np.sin(np.arctan2(p.P[:,2],p.P[:,0])*17)))[:,None])
    return {
    'head':(lambda:m.head(),(1350,360,84,4600)),'head_f':(lambda:f.head(),(1350,360,84,4600)),
    'hands':(lambda:m.hands(),(340,110,28,1500)),'hands_f':(lambda:f.hands(),(340,110,28,1500)),
    'bare':(lambda:m.bare(),(940,330,100,2300)),'forearms':(lambda:m.body.cut(np.minimum((m.at-.75)*.25,(2.0-m.at)*.25)),(240,90,28,600)),
    'shins':(lambda:m.body.cut(np.where(m.legw>.2,.64-m.y,-1)),(620,190,56,1400)),
    'trunk':(lambda:m.trunk().lip(.010),(400,180,56,1200)),'trunk_f':(lambda:f.trunk(.013).lip(.010),(400,180,56,1200)),'padded':(lambda:m.trunk(.028,shape=quilt).lip(.014),(520,190,56,1500)),'tabard':(lambda:m.trunk(.030,hole=.20,collar=-.012).lip(.010),(380,180,56,1200)),
    'yoke':(lambda:yoke(m),(180,70,20,420)),'under':(lambda:m.trunk(.006,hole=.60),(240,130,40,800)),'sleeves_tight':(lambda:m.sleeves(.006,.006,wrinkle=0),(200,110,40,800)),'hose_tight':(lambda:m.hose(.004),(240,150,48,900)),
    'sleeves':(lambda:m.sleeves().lip(.010),(340,150,48,1000)),'sleeves_f':(lambda:f.sleeves(.010,.010).lip(.010),(340,150,48,1000)),'sleeves_half':(lambda:m.sleeves(.025,.025,-.1,.90,wrinkle=.001).lip(.010),(250,110,40,700)),'sleeves_wide':(lambda:m.sleeves(.020,.028,flare=.036).lip(.018,2),(380,150,48,1000)),'sleeves_puff':(lambda:puffed(m),(480,170,48,1100)),
    'skirt':(lambda:m.skirt(.66,.006),(340,140,52,800)),'skirt_ride':(lambda:m.skirt(.80,.006,folds=8,deep=.005),(300,120,44,700)),'skirt_mail':(lambda:m.skirt(.63,folds=7,deep=.004,trim=.0001),(280,120,52,680)),'skirt_long':(lambda:m.skirt(.43,.006,folds=8,deep=.017),(400,160,60,940)),'robe':(lambda:m.skirt(.09,.006,folds=8,deep=.020,rows=11),(540,180,64,1040)),'kilt':(lambda:m.skirt(.74,.002,folds=12,deep=.008),(380,130,48,740)),
    'hose':(lambda:m.hose(),(360,180,56,1100)),'breeches':(lambda:m.hose(puff=lambda p:.012+.034*bump(p.P[:,1],.66,.10)*(p.P[:,1]<.95)+.004*np.sin(np.arctan2(p.P[:,2]-m.leg_axis(p.P)[:,1],p.P[:,0]-m.leg_axis(p.P)[:,0])*9)*bump(p.P[:,1],.66,.10),y1=.46).lip(.010),(340,140,48,900)),'trousers':(lambda:m.hose(it=22,puff=lambda p:.016+.022*bump(p.P[:,1],.34,.16)+.004*np.sin(p.P[:,1]*60+p.P[:,0]*30),y1=.10),(400,180,56,1100)),'trousers_in':(lambda:m.hose(it=22,puff=lambda p:.006+.024*bump(p.P[:,1],.58,.12)+.007*ss(.80,1.0,p.P[:,1])+.004*np.sin(p.P[:,1]*60+p.P[:,0]*30)*bump(p.P[:,1],.60,.14),y1=.30),(340,150,48,900)),
    'boots':(lambda:m.boots(),(360,150,52,1100)),'boots_low':(lambda:m.boots(.195,.011,cuff=False).lip(.008),(260,100,36,800)),'shoes':(lambda:m.boots(.115,.010,cuff=False).lip(.006),(210,80,28,700)),
    'cuirass':(lambda:m.cuirass(),(420,180,56,1300)),'faulds':(lambda:m.faulds(),(380,160,44,900)),'tassets':(lambda:m.tassets(),(100,40,16,200)),'pauldrons':(lambda:m.pauldrons(),(400,170,48,1200)),'spaulders':(lambda:caps(m),(210,90,32,560)),'armplate':(lambda:m.armplate(),(480,190,56,1500)),'vambraces':(lambda:vamb(m),(190,80,28,560)),'gauntlets':(lambda:m.gauntlets(),(460,170,44,1900)),'legplate':(lambda:m.legplate(),(720,280,76,2200)),'greaves':(lambda:greave(m),(200,90,32,700)),
    'scales':(lambda:m.scales().lip(.010),(620,200,56,1800)),'hood':(lambda:m.hood(),(340,150,52,1100)),'coif':(lambda:m.coif(),(340,150,52,1100)),'scarf':(lambda:m.scarf(),(300,100,32,800)),'fur':(lambda:m.fur(),(340,140,44,1000)),
    'hair':(lambda:m.scalp(.010),(200,90,32,900)),'hair_f':(lambda:f.scalp(.012),(200,90,32,900)),'bob':(lambda:m.scalp(.013)+m.locks(.13),(460,140,44,1300)),'long':(lambda:m.scalp(.013)+m.locks(.27,.02),(520,150,48,1400)),'bob_f':(lambda:f.scalp(.013)+f.locks(.13),(460,140,44,1300)),'long_f':(lambda:f.scalp(.013)+f.locks(.27,.02),(520,150,48,1400)),
    'tail':(lambda:tail(m),(420,130,44,1100)),'tail_f':(lambda:tail(f),(420,130,44,1100)),'braid':(lambda:braid(m),(460,150,48,1200)),'braid_f':(lambda:braid(f),(460,150,48,1200)),'curls':(lambda:curls(m),(620,190,48,1700)),'curls_f':(lambda:curls(f),(620,190,48,1700)),
    'moustache':(lambda:m.moustache(),(60,24,8,120)),'goatee':(lambda:m.beard(2),(130,44,12,320)),'beard':(lambda:m.beard(3),(180,70,24,700)),'beard_full':(lambda:m.beard(4),(240,76,24,800)),'beard_long':(lambda:m.beard(5),(260,80,24,800)),
    **{'%s%s'%(n,x):((lambda g=g,n=n:mark(g,n)),t) for x,g in(('',m),('_f',f)) for n,t in(('scar',(12,8,4,24)),('patch',(60,24,8,120)),('freckles',(60,20,6,120)))},
    'cloak':(lambda:m.cloak(),(440,170,56,1200)),'cape':(lambda:m.cloak(.78,.30,rows=8),(380,150,48,1000)),'cape_tied':(lambda:m.cloak(.80,.27,rows=8,tied=True),(380,150,48,1000)),'kilt_under':(lambda:m.skirt(.72,.004,y0=.955,folds=10,deep=.006),(320,110,44,600)),'overskirt':(lambda:m.skirt(.70,.020,folds=8,deep=.010,lining=False),(300,120,44,720)),
    **{'helm_'+h:((lambda h=h:m.helm(h)),t) for h,t in(('barbute',(340,130,40,1200)),('sallet',(320,120,36,1100)),('kettle',(340,130,40,1000)),('great',(460,150,40,1500)),('armet',(520,170,40,1700)),('morion',(360,130,40,1100)),('conical',(300,110,36,900)))},
    'belt':(lambda:m.belt(),(130,70,24,300)),'belt_high':(lambda:m.belt(t=.013),(130,70,24,300)),
    }
def tail(m): return m.scalp(.010,it=4)+m.tube([[0,1.668,.028],[0,1.665,.060],[0,1.63,.085],[0,1.56,.088],[0,1.49,.080],[0,1.44,.076]],[.020,.026,.030,.026,.018,.004],[{'head':1.}]*3+[{'head':.8,'spine_03':.2},{'head':.6,'spine_03':.4},{'head':.5,'spine_03':.5}],9,[0,0,.1,.2,.3,.4])
def braid(m):
    t=np.linspace(0,1,15); a=1.9-1.9*np.minimum(1,t*1.6); p=np.stack([.062*np.sin(t*2.4+.2)+.035*t,1.62-.33*t,.040-.135*t**1.2],1); return m.scalp(.010,it=4)+m.tube(p,[(.024-.010*x)*(1+.22*np.abs(np.sin(x*22))) for x in t],[{'head':1-.7*x,'spine_03':.7*x} for x in t],8)
def curls(m):
    p=m.scalp(.018,it=3); n=normals(p.P,p.T); r=np.random.RandomState(9); c=p.P[r.choice(len(p.P),70,replace=False)]; d=np.sqrt(((p.P[:,None]-c[None])**2).sum(2)).min(1); k=np.clip(1-(d/.016)**2,0,1); p.P=p.P+n*(.013*np.sqrt(k))[:,None]; p.N=None; p.shade*=.72+.36*np.sqrt(k); return p
def yoke(m):
    p=m.trunk(.021,hole=.62); return p.cut(p.P[:,1]-1.315).lip(.008)
def mark(g,n):
    h=g.head(); q=lambda pts,lift=.0012,k=3:g.patch(h,pts,0,lift,k); o=None
    if n=='scar': return q([(.030,1.668),(.034,1.668),(.056,1.590),(.053,1.588)],.0014,6)
    if n=='freckles':
        for x,y in((.030,1.606),(.040,1.600),(.050,1.606),(.036,1.594),(.022,1.600),(.046,1.592)):
            for s in(-1,1): p=q([(s*x-.0018,y+.0018),(s*x+.0018,y+.0018),(s*x+.0018,y-.0018),(s*x-.0018,y-.0018)],.0012,2); o=p if o is None else o+p
        return o
    c=g.J['l-eye']; R=.0235; a=np.linspace(0,1,8); rows=[]
    for r in(0.,.5,1.): f=np.arange(12)*2*np.pi/12; rows.append(np.stack([c[0]+.001+R*r*np.cos(f),c[1]+R*r*.92*np.sin(f),np.full(12,c[2]-.0215+.012*r*r)+.10*np.maximum(0,-(R*r*np.cos(f)))],1))
    from mesh import grid; p=grid(rows,Pt.one(36,'head'),0,flip=True)
    if normals(p.P,p.T)[:,2].mean()>0: p.T=p.T[:,::-1]
    # the strap goes round the head
    f=np.linspace(0,2*np.pi,30); b=np.stack([.0775*np.cos(f),1.650-.012*np.cos(f)*1.0,-.055+.1035*np.sin(f)],1); t=g.tube(b,[.0030]*30,{'head':1.},4); return p+t
def puffed(m):
    """slashed sleeves: a full puff at the shoulder, another at the elbow, and the shirt drawn out in bands"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector as V
    p=m.sleeves(.014,.012,wrinkle=0); x=m.arm(p.P,p.W); n=normals(p.P,p.T); p.P=p.P+n*(.038*bump(x,.40,.22)+.014*bump(x,1.32,.2))[:,None]; p.N=None; t=BVHTree.FromPolygons(p.P.tolist(),p.T.tolist()); o=p.lip(.010); n=normals(p.P,p.T)
    from mesh import grid, cKDTree
    near=cKDTree(p.P)
    for s in 'lr':
        a,b=m.P0['upperarm_'+s],m.P0['lowerarm_'+s]; u=(b-a)/np.linalg.norm(b-a); e=np.cross(u,[0,0,1.]); e/=np.linalg.norm(e); f=np.cross(u,e)
        for k in range(6):
            an=k*np.pi/3+.4; R=[]
            for h in np.linspace(.20,.72,6):
                row=[]
                for j in(-1,0,1):
                    q=an+j*(.13*np.sin(np.pi*(h-.17)/.58)+.02); d=e*np.cos(q)+f*np.sin(q); c=a+(b-a)*h; z=t.ray_cast(V(c),V(d),.3)[0]; row.append((np.array(z) if z is not None else c+d*.09)+d*.0035)
                R.append(row)
            R=np.array(R); _,i=near.query(R.reshape(-1,3)); g=grid(R,p.W[i],1,closed=False)
            if (normals(g.P,g.T)*n[i]).sum()<0: g.T=g.T[:,::-1]
            o=o+g
    return o
def caps(m):
    o=None
    for s in 'lr':
        c=m.P0['upperarm_'+s]; d=m.P0['lowerarm_'+s]-c; d/=np.linalg.norm(d); x=-1 if s=='l' else 1; ax=-d*.35+np.array([x*.55,.78,0]); p=m.as_body(m.ball(c+[x*.004,-.006,0],ax,(.095,.090),.05,1.,{'upperarm_'+s:.6,'clavicle_'+s:.4},16,5,(1.,1.1))).lip(.010); o=p if o is None else o+p
        o=o+m.band(c,d,.076,.082,.03,.085,{'upperarm_'+s:1.},16,(1,1.06),bulge=.002).lip(.008)
    return o
def vamb(m):
    p=m.body.cut(np.minimum((m.at-1.22)*.25,(1.96-m.at)*.25)); p.smooth(20); p.swell(.024); return p.lip(.012)
def greave(m):
    p=m.body.cut(np.where(m.legw>.35,np.minimum(m.y-.15,.50-m.y),-1)); p.smooth(22); p.swell(.023); return p.lip(.012)
def write(parts,out):
    head=[];blob=b''
    for n,(P,N,C,U,I,M) in parts.items():
        head.append({'name':n,'at':len(blob),'cover':1}); blob+=struct.pack('<II',len(P),len(I))+np.asarray(P,'<f4').tobytes()+np.asarray(N,'<f4').tobytes()+np.asarray(C,'u1').tobytes()+np.asarray(U,'<f4').tobytes()+np.asarray(I,'<u4').tobytes()+np.asarray(M,'<i8').tobytes()
    head.append({'name':'covers','list':La.COVERS}); h=json.dumps(head).encode(); open(out,'wb').write(struct.pack('<I',len(h))+h+blob)
def rigged(W):
    o=np.argsort(-W,1)[:,:2]; a=np.take_along_axis(W,o,1); w=a[:,1]/np.maximum(a.sum(1),1e-9); w[w<.03]=0; o[w==0,1]=o[w==0,0]; return np.stack([o[:,0]+64.*o[:,1],np.minimum(w,.5)],1)
def bake(name,p,occ):
    N=p.normal(); N=N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9); own=(np.vstack([occ.P,p.P]),np.vstack([occ.T,p.T+len(occ.P)])); a=hollows(p.P,N,own,70); return p.shade*(.50+.50*np.clip(a*1.15,0,1))
def make_parts(out,only=None):
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True)
    m=Pt.build(); f=Pt.build('f',m); res={}; tot=[0]*4; t0=time.time()
    core=m.body.copy(); core.smooth(3); core.swell(-.004)
    made={n:(make(),tris) for n,(make,tris) in table(m,f).items() if not only or n in only}
    for p,_ in made.values(): p.N=p.normal()
    tr=La.trees({n:p for n,(p,_) in made.items()}); print('shapes %.0f s'%(time.time()-t0),flush=True)
    for n,(p,tris) in made.items():
        p.shade=bake(n,p,core)
        for l,t in enumerate(tris):
            q=p.thin(t)
            if n in tr and La.RANK[n]>=1 and not n.startswith('helm') and len(q.T)<len(p.T): q=La.fill(q,tr[n][0])
            if n.startswith('head') and l!=2: g=f if n.endswith('_f') else m; q=q+g.eyes(l)+g.brows(l)
            N=q.normal(); C=np.stack([np.clip(q.shade*200,0,255),q.slot*30,np.zeros(len(q.P)),np.clip(q.flap*255,0,255)],1).round().astype('u1'); res['%s/%d'%(n,l)]=(q.P,N,C,rigged(q.W),q.T[:,::-1].ravel(),La.masks(n,q.P,N,tr)); tot[l]+=len(q.T)
        print('%-12s %5d ->'%(n,len(p.T)),[len(res['%s/%d'%(n,l)][4])//3 for l in range(4)],flush=True)
    write(res,out); print('parts',len(res),'triangles',tot,'%.0f s'%(time.time()-t0),os.path.getsize(out)//1024,'KB')
def make_moves(out,only=None):
    """texture: the cards of the clips first (row = set, column = slot), then the frames. A frame is every bone x 2 texels
    (turn, then point), in columns; row 15 holds the joints at rest; card = (column, first row, frames, seconds, minus if it does not loop)"""
    import moves as Mv, clear as C
    from scipy.spatial.transform import Rotation as Ro
    t0=time.time(); m=Pt.build(); r=m.r; keep=os.environ.get('MEN_CACHE'); todo=[st for st in Mv.SETS if not only or st in only]          # MEN_CACHE: a folder where each set is kept, to make only some of them again
    import multiprocessing as mp
    global _one
    def _one(st):
        S=Mv.Sets(r); S.hang=C.Hang(S.cl); o=getattr(S,st)(); o.setdefault('spare',o['ease']); print(st,'%.0f s'%(time.time()-t0),'cloth still in the leg, worst %.3f m'%max(v for k,v in S.told),flush=True)
        if keep: import pickle; pickle.dump({k:(c.D,c.p,c.W,c.secs,c.loop) for k,c in o.items()},open('%s/%s.pkl'%(keep,st),'wb'))
        return o
    with mp.get_context('fork').Pool(os.cpu_count()) as pool: made=dict(zip(todo,pool.map(_one,todo,1)))
    if keep and only:
        import pickle
        for st in Mv.SETS:
            if st not in made and os.path.exists('%s/%s.pkl'%(keep,st)): made[st]={k:Mv.Clip(*v) for k,v in pickle.load(open('%s/%s.pkl'%(keep,st),'rb')).items()}
        only=None
    NB=len(B.BONES); rest=np.vstack([r.pos,np.repeat(Mv.GRIP[None],4,0),C.HINGES]); H=512; step=2*NB; col=0; row=16; cards=np.zeros((len(Mv.SETS),16,4),np.float32); tex=np.zeros((H,step*24,4),np.float32); used={}; n=0
    for i,st in enumerate(Mv.SETS):
        if only and st not in only: continue
        o=made[st]
        for j,sl in enumerate(Mv.SLOTS):
            c=o[sl]; F=len(c.D); key=(st,c.D.tobytes()[:4096]+c.p.tobytes()+c.W[0][1].tobytes())
            if key not in used:
                D=np.concatenate([c.D]+[w[0][:,None] for w in c.W],1); p=np.concatenate([c.p]+[w[1][:,None] for w in c.W],1); assert D.shape[1]==NB
                # weapon and shield are told from the hand and the forearm that carry them
                for b,up in((22,B.BI['hand_r']),(23,B.BI['hand_l' if st in('bow','horsebow') else 'lowerarm_l'])): p[:,b]=np.einsum('fji,fj->fi',D[:,up],p[:,b]-p[:,up])+rest[up]; D[:,b]=np.einsum('fji,fjk->fik',D[:,up],D[:,b])
                q=Ro.from_matrix(D.reshape(-1,3,3)).as_quat().reshape(F,NB,4)
                for f in range(1,F): sg=np.sign((q[f]*q[f-1]).sum(1)); sg[sg==0]=1; q[f]*=sg[:,None]
                if row+F>H: col+=1; row=0
                k=q*0; k[...,:3]=p; b=np.stack([q,k],2).reshape(F,step,4); tex[row:row+F,col*step:(col+1)*step]=b; used[key]=(col*step,row,F); row+=F; n+=F
            x,y,F=used[key]; cards[i,j]=(x,y,F,c.secs if c.loop else -c.secs)
    W=(col+1)*step; tex=tex[:,:W]
    for i in range(len(Mv.SETS)): tex[i,:16]=cards[i]
    tex[15,:NB,:3]=rest                      # where each bone sits in the resting shape
    for i,x in enumerate('lr'): g,a,_,_=r.grip(x); tex[15,NB+2*i,:3]=g; tex[15,NB+1+2*i,:3]=a      # middle of each fist, and the way of its thumb
    with open(out,'wb') as f: f.write(struct.pack('<II',W,H)); f.write(tex.astype('<f2').tobytes())
    print('texture',W,'x',H,'frames',n,os.path.getsize(out)//1024,'KB')
if __name__=='__main__':
    {'parts':make_parts,'moves':make_moves}[sys.argv[1]](sys.argv[2],*([set(sys.argv[3].split(','))] if len(sys.argv)>3 else []))
