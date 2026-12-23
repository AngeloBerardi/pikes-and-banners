#!/usr/bin/env python3
"""Builds the men: bodies, clothes, armour, hair (assets/models/men.res) and their movements
(assets/models/moves.res). Free sources, all CC0, to be fetched first (see README.md):
MakeHuman's base mesh and targets, Mesh2Motion's clips as plain .glb.
  python3 tools/men/make_men.py parts OUT.bin | moves OUT.bin"""
import sys, os, json, struct, time, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import body as B, parts as Pt
from mesh import Part, hollows, normals
def bump(x,c,w): return np.exp(-((np.asarray(x,float)-c)/w)**2)
# name -> (how it is made, triangles near / middle / far / for portraits)
def table(m,f):
    ss=Pt.ss; quilt=lambda p:setattr(p,'P',p.P+normals(p.P,p.T)*(.0035*np.abs(np.sin(np.arctan2(p.P[:,2],p.P[:,0])*17)))[:,None])
    return {
    'head':(lambda:m.head(),(1350,360,84,4600)),'head_f':(lambda:f.head(),(1350,360,84,4600)),
    'hands':(lambda:m.hands(),(340,110,28,1500)),'hands_f':(lambda:f.hands(),(340,110,28,1500)),
    'arms':(lambda:m.body.cut(np.minimum((m.wa-.05)*.12,(2.0-m.at)*.25)),(420,150,44,1000)),'forearms':(lambda:m.body.cut(np.minimum((m.at-.75)*.25,(2.0-m.at)*.25)),(240,90,28,600)),
    'chest':(lambda:m.body.cut(np.minimum.reduce([m.neck(m.body.P,.03),(.4-m.wa)*.12,m.y-1.0])),(520,190,60,1300)),'shins':(lambda:m.body.cut(np.where(m.legw>.2,.64-m.y,-1)),(620,190,56,1400)),
    'trunk':(lambda:m.trunk().lip(.010),(400,180,56,1200)),'trunk_f':(lambda:f.trunk(.013).lip(.010),(400,180,56,1200)),'padded':(lambda:m.trunk(.028,shape=quilt).lip(.014),(520,190,56,1500)),'tabard':(lambda:m.trunk(.030,hole=.30,collar=-.012).lip(.010),(380,180,56,1200)),
    'yoke':(lambda:yoke(m),(180,70,20,420)),'under':(lambda:m.trunk(.006,hole=.60),(240,130,40,800)),'sleeves_tight':(lambda:m.sleeves(.006,.006,wrinkle=0),(200,110,40,800)),'hose_tight':(lambda:m.hose(.004),(240,150,48,900)),
    'sleeves':(lambda:m.sleeves().lip(.010),(340,150,48,1000)),'sleeves_f':(lambda:f.sleeves(.010,.010).lip(.010),(340,150,48,1000)),'sleeves_half':(lambda:m.sleeves(.021,.020,-.1,1.05,wrinkle=.001).lip(.010),(250,110,40,700)),'sleeves_wide':(lambda:m.sleeves(.020,.028,flare=.036).lip(.018,2),(380,150,48,1000)),'sleeves_puff':(lambda:puffed(m),(380,140,48,900)),
    'skirt':(lambda:m.skirt(.66,.235,.185),(320,130,48,760)),'skirt_mail':(lambda:m.skirt(.63,.238,.190,folds=7,deep=.006,trim=.0001),(260,110,48,640)),'skirt_long':(lambda:m.skirt(.43,.275,.220,folds=8,deep=.020),(380,150,56,900)),'robe':(lambda:m.skirt(.09,.300,.240,folds=8,deep=.022,rows=11),(520,170,60,1000)),'kilt':(lambda:m.skirt(.74,.225,.178,folds=12,deep=.010),(360,120,44,700)),
    'hose':(lambda:m.hose(),(360,180,56,1100)),'breeches':(lambda:m.hose(puff=lambda p:.012+.034*bump(p.P[:,1],.66,.10)*(p.P[:,1]<.95)+.004*np.sin(np.arctan2(p.P[:,2]-m.leg_axis(p.P)[:,1],p.P[:,0]-m.leg_axis(p.P)[:,0])*9)*bump(p.P[:,1],.66,.10),y1=.46).lip(.010),(340,140,48,900)),'trousers':(lambda:m.hose(it=22,puff=lambda p:.016+.022*bump(p.P[:,1],.34,.16)+.004*np.sin(p.P[:,1]*60+p.P[:,0]*30),y1=.10),(400,180,56,1100)),
    'boots':(lambda:m.boots(),(360,150,52,1100)),'boots_low':(lambda:m.boots(.21,cuff=False).lip(.008),(260,100,36,800)),'shoes':(lambda:m.boots(.115,.010,cuff=False).lip(.006),(210,80,28,700)),
    'cuirass':(lambda:m.cuirass(),(420,180,56,1300)),'faulds':(lambda:m.faulds(),(300,130,40,900)),'tassets':(lambda:m.tassets(),(100,40,16,200)),'pauldrons':(lambda:m.pauldrons(),(400,170,48,1200)),'spaulders':(lambda:caps(m),(210,90,32,560)),'armplate':(lambda:m.armplate(),(480,190,56,1500)),'vambraces':(lambda:vamb(m),(190,80,28,560)),'gauntlets':(lambda:m.gauntlets(),(460,170,44,1900)),'legplate':(lambda:m.legplate(),(720,280,76,2200)),'greaves':(lambda:greave(m),(200,90,32,700)),
    'scales':(lambda:m.scales().lip(.010),(620,200,56,1800)),'hood':(lambda:m.hood(),(340,150,52,1100)),'coif':(lambda:m.coif(),(340,150,52,1100)),'scarf':(lambda:m.scarf(),(300,100,32,800)),'fur':(lambda:m.fur(),(340,140,44,1000)),
    'hair':(lambda:m.scalp(.010),(200,90,32,900)),'hair_f':(lambda:f.scalp(.012),(200,90,32,900)),'bob':(lambda:m.scalp(.013)+m.locks(.13),(460,140,44,1300)),'long':(lambda:m.scalp(.013)+m.locks(.27,.02),(520,150,48,1400)),'bob_f':(lambda:f.scalp(.013)+f.locks(.13),(460,140,44,1300)),'long_f':(lambda:f.scalp(.013)+f.locks(.27,.02),(520,150,48,1400)),
    'tail':(lambda:tail(m),(420,130,44,1100)),'tail_f':(lambda:tail(f),(420,130,44,1100)),'braid':(lambda:braid(m),(460,150,48,1200)),'braid_f':(lambda:braid(f),(460,150,48,1200)),'curls':(lambda:curls(m),(620,190,48,1700)),'curls_f':(lambda:curls(f),(620,190,48,1700)),
    'moustache':(lambda:m.moustache(),(60,24,8,120)),'goatee':(lambda:m.beard(2),(130,44,12,320)),'beard':(lambda:m.beard(3),(180,70,24,700)),'beard_full':(lambda:m.beard(4),(240,76,24,800)),'beard_long':(lambda:m.beard(5),(260,80,24,800)),
    **{'%s%s'%(n,x):((lambda g=g,n=n:mark(g,n)),t) for x,g in(('',m),('_f',f)) for n,t in(('scar',(12,8,4,24)),('patch',(60,24,8,120)),('freckles',(60,20,6,120)))},
    'cloak':(lambda:m.cloak(),(440,170,56,1200)),'cape':(lambda:m.cloak(.78,.30,rows=8),(380,150,48,1000)),'kilt_under':(lambda:m.skirt(.72,.262,.212,y0=.955,folds=10,deep=.012,top=(.214,.166)),(300,100,40,560)),'overskirt':(lambda:m.skirt(.70,.258,.210,folds=8,deep=.013,over=.014),(300,120,44,720)),
    **{'helm_'+h:((lambda h=h:m.helm(h)),t) for h,t in(('barbute',(340,130,40,1200)),('sallet',(320,120,36,1100)),('kettle',(340,130,40,1000)),('great',(460,150,40,1500)),('armet',(520,170,40,1700)),('morion',(360,130,40,1100)),('conical',(300,110,36,900)))},
    'belt':(lambda:m.belt(),(130,70,24,300)),'belt_high':(lambda:m.belt(t=.012),(130,70,24,300)),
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
    p=m.sleeves(.014,.012,wrinkle=0); x=m.arm(p.P,p.W); n=normals(p.P,p.T); p.P=p.P+n*(.038*bump(x,.40,.22)+.014*bump(x,1.32,.2))[:,None]; g=np.sin(np.arctan2(n[:,1],n[:,2])*6); p.slot[(g>.70)&(x>.14)&(x<.74)]=1; p.shade*=1-.25*(np.abs(g-.72)<.16)*(x>.1)*(x<.78); p.N=None; return p.lip(.010)
def caps(m):
    o=None
    for s in 'lr':
        c=m.P0['upperarm_'+s]; d=m.P0['lowerarm_'+s]-c; d/=np.linalg.norm(d); x=-1 if s=='l' else 1; ax=-d*.35+np.array([x*.55,.78,0]); p=m.ball(c+[x*.004,-.006,0],ax,(.092,.086),.05,.99,{'upperarm_'+s:.6,'clavicle_'+s:.4},16,5,(1.,1.1)).lip(.010); o=p if o is None else o+p
        o=o+m.band(c,d,.076,.082,.03,.085,{'upperarm_'+s:1.},16,(1,1.06),bulge=.002).lip(.008)
    return o
def vamb(m):
    p=m.body.cut(np.minimum((m.at-1.22)*.25,(1.96-m.at)*.25)); p.smooth(20); p.swell(.024); return p.lip(.012)
def greave(m):
    p=m.body.cut(np.where(m.legw>.35,np.minimum(m.y-.12,.50-m.y),-1)); p.smooth(22); p.swell(.019); return p.lip(.012)
def write(parts,out):
    head=[];blob=b''
    for n,(P,N,C,U,I) in parts.items():
        head.append({'name':n,'at':len(blob)}); blob+=struct.pack('<II',len(P),len(I))+np.asarray(P,'<f4').tobytes()+np.asarray(N,'<f4').tobytes()+np.asarray(C,'u1').tobytes()+np.asarray(U,'<f4').tobytes()+np.asarray(I,'<u4').tobytes()
    h=json.dumps(head).encode(); open(out,'wb').write(struct.pack('<I',len(h))+h+blob)
def rigged(W):
    o=np.argsort(-W,1)[:,:2]; a=np.take_along_axis(W,o,1); w=a[:,1]/np.maximum(a.sum(1),1e-9); w[w<.03]=0; o[w==0,1]=o[w==0,0]; return np.stack([o[:,0]+32.*o[:,1],np.minimum(w,.5)],1)
def bake(name,p,occ):
    N=p.normal(); N=N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9); own=(np.vstack([occ.P,p.P]),np.vstack([occ.T,p.T+len(occ.P)])); a=hollows(p.P,N,own,70); return p.shade*(.50+.50*np.clip(a*1.15,0,1))
def make_parts(out,only=None):
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True)
    m=Pt.build(); f=Pt.build('f',m); res={}; tot=[0]*4; t0=time.time()
    core=m.body.copy(); core.smooth(3); core.swell(-.004)
    for n,(make,tris) in table(m,f).items():
        if only and n not in only: continue
        p=make(); p.N=p.normal(); p.shade=bake(n,p,core)
        for l,t in enumerate(tris):
            q=p.thin(t)
            if n.startswith('head') and l!=2: g=f if n.endswith('_f') else m; q=q+g.eyes(l)+g.brows(l)
            N=q.normal(); C=np.stack([np.clip(q.shade*200,0,255),q.slot*30,np.zeros(len(q.P)),np.clip(q.flap*255,0,255)],1).round().astype('u1'); res['%s/%d'%(n,l)]=(q.P,N,C,rigged(q.W),q.T[:,::-1].ravel()); tot[l]+=len(q.T)
        print('%-12s %5d ->'%(n,len(p.T)),[len(res['%s/%d'%(n,l)][4])//3 for l in range(4)],flush=True)
    write(res,out); print('parts',len(res),'triangles',tot,'%.0f s'%(time.time()-t0),os.path.getsize(out)//1024,'KB')
def make_moves(out):
    """texture: the cards of the clips first (row = set, column = slot), then the frames. A frame is 26 bones x 2 texels
    (turn, then point), laid in columns of 52; row 15 holds the joints at rest; card = (column, first row, frames, seconds, minus if it does not loop)"""
    import moves as Mv, rig as R
    from scipy.spatial.transform import Rotation as Ro
    V,J,M=B.build(B.MALE); r=R.Rig(V,J,M); S=Mv.Sets(r); rest=np.vstack([r.pos,np.repeat(Mv.GRIP[None],4,0)]); H=512; col=0; row=16; cards=np.zeros((len(Mv.SETS),16,4),np.float32); W=52*20; tex=np.zeros((H,W,4),np.float32); used={}; n=0
    for i,st in enumerate(Mv.SETS):
        o=getattr(S,st)(); o.setdefault('spare',o['ease'])
        for j,sl in enumerate(Mv.SLOTS):
            c=o[sl]; F=len(c.D); key=(st,id(c))
            if key not in used:
                D=np.concatenate([c.D]+[w[0][:,None] for w in c.W],1); p=np.concatenate([c.p]+[w[1][:,None] for w in c.W],1); q=Ro.from_matrix(D.reshape(-1,3,3)).as_quat().reshape(F,26,4)
                for f in range(1,F): sg=np.sign((q[f]*q[f-1]).sum(1)); sg[sg==0]=1; q[f]*=sg[:,None]
                if row+F>H: col+=1; row=16 if col*52<256 else 0
                k=q*0; k[...,:3]=p; b=np.stack([q,k],2).reshape(F,52,4); tex[row:row+F,col*52:col*52+52]=b; used[key]=(col*52,row,F); row+=F; n+=F
            x,y,F=used[key]; cards[i,j]=(x,y,F,c.secs if c.loop else -c.secs)
        print(st,'frames so far',n,flush=True)
    W=(col+1)*52; tex=tex[:,:W]; tex[:16,:]=0; 
    for i in range(len(Mv.SETS)): tex[i,:16]=cards[i]
    tex[15,:26,:3]=rest                      # where each bone sits in the resting shape
    for i,x in enumerate('lr'): g,a,_,_=r.grip(x); tex[15,26+2*i,:3]=g; tex[15,27+2*i,:3]=a      # middle of each fist, and the way of its thumb
    with open(out,'wb') as f: f.write(struct.pack('<II',W,H)); f.write(tex.astype('<f2').tobytes())
    print('texture',W,'x',H,'frames',n,os.path.getsize(out)//1024,'KB')
if __name__=='__main__':
    {'parts':make_parts,'moves':make_moves}[sys.argv[1]](sys.argv[2],*([set(sys.argv[3].split(','))] if len(sys.argv)>3 else []))
