"""The movements of the men: free clips (Mesh2Motion, CC0) cut, mixed and fitted to each weapon.
make() gives {set: {slot: Clip(D, p, W, secs, loop)}}: 22 body bones and 4 carried things (weapon,
off hand, nock of the string, arrow), each a rotation and a point per frame."""
import numpy as np, body as B, rig as R, clear as C, living as Lv
from scipy.spatial.transform import Rotation as Ro, Slerp
BI=B.BI; UP=np.array([0,1.,0]); FW=np.array([0,0,-1.]); RT=np.array([1.,0,0])
SLOTS=['ready','ease','walk','run','actA','actB','actC','hit','down','brace','cheer','panic','back','front','slump','spare']
SETS=['sword','spear','pike','pole','great','bow','gun','throw','pipe','plain','lancer','rider','horsebow','horsegun']
GRIP=np.array([0,1.,0])          # where the hand holds a carried thing, in that thing's own space
def nrm(v): return v/np.linalg.norm(v)
def basis(y,fwd):
    """a turn that takes +Y to y and -Z as near as may be to fwd"""
    y=nrm(np.asarray(y,float)); z=-(np.asarray(fwd,float)-y*(np.asarray(fwd,float)@y)); 
    if np.linalg.norm(z)<1e-4: z=np.cross(RT,y)
    z=nrm(z); return np.stack([np.cross(y,z),y,z],1)
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
class Mo:
    """local turns of the 22 bones and the way of the hips"""
    def __init__(s,q,root,fps=30.): s.q=q; s.root=root; s.fps=fps
    F=property(lambda s:len(s.root)); dur=property(lambda s:(s.F-1)/s.fps)
    def at(s,ts):
        ts=np.clip(np.asarray(ts,float),0,s.dur); f=ts*s.fps; t0=np.arange(s.F)
        q=np.stack([Slerp(t0,Ro.from_quat(s.q[:,b]))(f).as_quat() for b in range(22)],1) if s.F>1 else np.repeat(s.q,len(ts),0)
        r=np.stack([np.interp(f,t0,s.root[:,i]) for i in range(3)],1); return Mo(q,r,s.fps)
    def loop(s,secs=None,F=None,phase=0.):
        """a closed loop of F frames (the last not repeated)"""
        F=F or max(2,int(round((secs or s.dur)*24))); return s.at(((np.arange(F)/F+phase)%1.)*s.dur)
    fk=None
    def warp(s,marks,F,brisk=.36):
        """marks: [(progress, seconds)...]; brisk: metres a hand may go from one frame to the next"""
        from scipy.interpolate import PchipInterpolator
        N=F*12; u=np.linspace(0,1,N); t=PchipInterpolator([m[0] for m in marks],[m[1] for m in marks])(u) if len(marks)>2 else np.interp(u,[m[0] for m in marks],[m[1] for m in marks])
        if Mo.fk is not None and brisk:
            # no hand is quicker than a hand can be: the time it takes is borrowed from where he hardly moves
            p=Mo.fk(s.at(t))[1]; v=np.max([np.linalg.norm(np.gradient(p[:,BI[b]],axis=0),axis=1) for b in('hand_r','hand_l')],0)*12; w=np.ones(N)
            for _ in range(12): w=np.maximum(w,v/brisk*(w.sum()/N)); w=gaussian_filter1d(w,5,mode='nearest')
            c=np.r_[0,np.cumsum((w[1:]+w[:-1])/2)]; c/=c[-1]; t=np.interp(np.linspace(0,1,N),c,t)
        a=s.at(t); q=gaussian_filter1d(a.q,7,axis=0,mode='nearest'); a=Mo(q/np.linalg.norm(q,axis=-1,keepdims=True),gaussian_filter1d(a.root,7,axis=0,mode='nearest'),s.fps); k=np.round(np.linspace(0,N-1,F)).astype(int); return Mo(a.q[k],a.root[k],s.fps)
    def mix(s,o,w,bones=None,root=None):
        """toward o by w (a number or one per frame) on the named bones"""
        w=np.broadcast_to(np.asarray(w,float),(s.F,)); o=o if o.F==s.F else Mo(np.repeat(o.q[:1],s.F,0),np.repeat(o.root[:1],s.F,0)) if o.F==1 else o.at(np.linspace(0,o.dur,s.F))
        q=s.q.copy(); bs=range(22) if bones is None else [BI[b] for b in bones]
        for b in bs:
            a,c=s.q[:,b],o.q[:,b].copy(); sg=np.sign((a*c).sum(1)); sg[sg==0]=1; m=a*(1-w[:,None])+c*sg[:,None]*w[:,None]; q[:,b]=m/np.linalg.norm(m,axis=1,keepdims=True)
        rw=w if (bones is None and root is None) or root else np.zeros(s.F)
        return Mo(q,s.root*(1-rw[:,None])+o.root*rw[:,None],s.fps)
    def turn(s,bone,axis,deg):
        """turns a bone round an axis of its parent's space"""
        a=np.broadcast_to(np.asarray(deg,float),(s.F,)); ax=nrm(np.asarray(axis,float)); q=s.q.copy(); q[:,BI[bone]]=(Ro.from_rotvec(np.radians(a)[:,None]*ax)*Ro.from_quat(s.q[:,BI[bone]])).as_quat(); return Mo(q,s.root.copy(),s.fps)
    def move(s,v): return Mo(s.q.copy(),s.root+np.asarray(v),s.fps)
UPPER=[b for b in B.BONES[:22] if b.split('_')[0] in('spine','neck','head','clavicle','upperarm','lowerarm','hand')]
ARMS=[b for b in UPPER if b.split('_')[0] in('clavicle','upperarm','lowerarm','hand')]
LEGS=[b for b in B.BONES[:22] if b.split('_')[0] in('thigh','calf','foot','ball')]
class Clip:
    def __init__(s,D,p,W,secs,loop): s.D,s.p,s.W,s.secs,s.loop=D,p,W,secs,loop
class Maker:
    def __init__(s,rig): s.r=rig; s.g={m:rig.grip(m) for m in 'lr'}; s.cache={}; s.cl=C.Clear(rig); s.hang=None; s.horse=False; s.kit='sword'; s._far=None; s._sh=None; s._bl=None; s.told=[]; Mo.fk=staticmethod(s.fk); s.st=Lv.Stage(s,Mo)
    def clip(s,name):
        if name not in s.cache:
            D,p=s.r.play(name); L=np.zeros_like(D)
            for b in range(22): L[:,b]=D[:,b] if b==0 else np.swapaxes(D[:,s.r.par[b]],1,2)@D[:,b]
            q=np.stack([Ro.from_matrix(L[:,b]).as_quat() for b in range(22)],1)
            for f in range(1,len(q)):
                sg=np.sign((q[f]*q[f-1]).sum(1)); sg[sg==0]=1; q[f]*=sg[:,None]
            root=p[:,0].copy(); s.cache[name]=Mo(q,root)
        return s.cache[name]
    def fk(s,m):
        D=np.zeros((m.F,22,3,3)); p=np.zeros((m.F,22,3)); p[:,0]=m.root
        for b in range(22):
            l=Ro.from_quat(m.q[:,b]).as_matrix(); q=s.r.par[b]
            if b==0: D[:,0]=l
            else: D[:,b]=D[:,q]@l; p[:,b]=p[:,q]+np.einsum('fij,j->fi',D[:,q],s.r.pos[b]-s.r.pos[q])
        return D,p
    def backbone(s,m,loop,most=42.):
        """the trunk turns on the hips as far as a back can"""
        D,_=s.fk(m); N=np.einsum('fji,fjk->fik',D[:,0],D[:,BI['spine_03']]); t=np.abs(np.degrees(np.arctan2(N[:,0,2],N[:,2,2]))); w=np.clip(1-most/np.maximum(t,1),0,1)
        if w.max()<.02: return m
        w=gaussian_filter1d(maximum_filter1d(w,3,mode='wrap' if loop else 'nearest'),1.2,mode='wrap' if loop else 'nearest'); q=m.q.copy()
        for b in('spine_01','spine_02','spine_03'): r=Ro.from_quat(q[:,BI[b]]).as_rotvec(); q[:,BI[b]]=Ro.from_rotvec(r*(1-w)[:,None]).as_quat()
        return Mo(q,m.root.copy(),m.fps)
    def sole(s,D,p):
        """lowest point of the feet in each frame"""
        y=[]
        for m in 'lr':
            for b,off in(('foot_'+m,[0,-.072,.055]),('ball_'+m,[0,-.010,-.095]),('ball_'+m,[0,-.010,0.])):
                k=BI[b]; y.append((D[:,k]@np.asarray(off,float))[:,1]+p[:,k,1])
        return np.min(y,0)
    def ground(s,D,p,each=False):
        y=s.sole(D,p); p[:,:,1]-=(y if each else y.min())[...,None] if each else y.min()
    def fist(s,D,p,m):
        """the middle of the fist and its axes, frame by frame: point, thumb side, knuckles, palm"""
        g,a,d,n=s.g[m]; k=BI['hand_'+m]; H=D[:,k]; return H@(g-s.r.pos[k])+p[:,k],H@a,H@d,H@n
    def reach(s,D,p,m,at,axis=None,w=1.,pole=None,hold=1.):
        """brings the fist of one hand to `at` (a point per frame), with the thing held along `axis`"""
        F=len(D); u,l,h=(BI[x+m] for x in('upperarm_','lowerarm_','hand_')); P=s.r.pos; w=np.broadcast_to(np.asarray(w,float),(F,)); g,a,_,_=s.g[m]
        at=np.broadcast_to(np.asarray(at,float),(F,3)); axis=None if axis is None else np.broadcast_to(np.asarray(axis,float),(F,3))
        lu=np.linalg.norm(P[l]-P[u]); lf=np.linalg.norm(P[h]-P[l])
        for f in range(F):
            if w[f]<=0: continue
            H=D[f,h].copy()
            if axis is not None:
                c=H@a; t=nrm(axis[f]); t=t if c@t>-.2 or hold==2 else -t; H=B.rot(*_arc(c,t,hold if hold<=1 else 1.))@H
            for it in range(2):
                old=H@(g-P[h])+p[f,h]; goal=old*(1-w[f])+at[f]*w[f]; wr=goal-H@(g-P[h])        # the wrist
                S=p[f,u]; d=wr-S; L=np.linalg.norm(d); L2=min(L,lu+lf-.004); d=d/max(L,1e-6); wr=S+d*L2
                e=(pole if pole is not None else p[f,l]-S); e=np.asarray(e,float); e=e-d*(e@d); e=nrm(e) if np.linalg.norm(e)>1e-5 else nrm(np.cross(d,RT))
                ca=np.clip((lu*lu+L2*L2-lf*lf)/(2*lu*L2),-1,1); E=S+(d*ca+e*np.sqrt(1-ca*ca))*lu
                D[f,u]=B.arc(D[f,u]@(P[l]-P[u]),E-S)@D[f,u]; p[f,l]=E
                D[f,l]=B.arc(D[f,l]@(P[h]-P[l]),wr-E)@D[f,l]; p[f,h]=wr
            D[f,h]=H
def _arc(a,b,k=1.):
    a,b=nrm(a),nrm(b); v=np.cross(a,b); n=np.linalg.norm(v)
    return (v/n if n>1e-8 else RT),np.arctan2(n,a@b)*k
def pack_q(D): return Ro.from_matrix(D.reshape(-1,3,3)).as_quat().reshape(D.shape[:-2]+(4,))

# ------------------------------------------------------------------ what is carried, and how
def lie(R0,t0,k,side,F):
    """a thing let go: it drops and lies flat on the ground beside him; k = how far it has fallen"""
    R1=np.empty_like(R0); t1=t0.copy()
    for f in range(F):
        y=R0[f][:,1].copy(); y[1]=0; y=nrm(y) if np.linalg.norm(y)>.05 else FW; flat=basis(y,[0,-1,0]) ; a=Ro.from_matrix(np.stack([R0[f],flat])); R1[f]=Slerp([0,1],a)([k[f]]).as_matrix()[0]
    t1[:,1]=t0[:,1]*(1-k)+.045*k; return R1,t1
def rod(a,b,n,z=0.): return np.stack([np.zeros(n),np.linspace(a,b,n),np.full(n,float(z))],1)
SHIELDED=('sword','spear','throw','lancer','rider'); BOWS=('bow','horsebow')
# what peasants hold (soldiers' things are measured: envelope.py)
TOOL=np.vstack([rod(-.75,.64,24),[[0,.52,-.19],[0,.56,-.10]]])
class Sets(Maker):
    def arm_with(s,name):
        """from here on the movements are made for this way of being armed"""
        s.kit=name; s.cl.kit=name; s.horse=name in('lancer','rider','horsebow','horsegun')
    def cleared(s,D,p,loop,free='',cloth=None,lie=None,loose=False):
        """loose: what he carried lies about, his hands are empty"""
        main='l' if s.kit in BOWS else 'r'; way=None; pts=TOOL if s.kit=='plain' else s.cl.get('off' if main=='l' else 'weapon')
        if main not in free and not loose:
            if main=='l': g,a,d,n=s.fist(D,p,'l'); way=np.stack([basis(a[f],nrm(d[f]*.8+FW*.6)) for f in range(len(D))])
            else:
                way=s.held(D,p,'r',{'sword':18.,'rider':18.}.get(s.kit,0.))[0]
                if s.kit in('gun','horsegun'): way=np.stack([basis(x[:,1],[0,-1,0]) for x in way])
        o=s.kept(D,p,(pts,way) if way is not None else None,loop,free,cloth,lie,loose,main); s._sh=o.get('shield'); s._bl=o.get('blade') if lie is not None and main=='r' else None
    def kept(s,D,p,blade,loop,free,cloth,lie,loose,main):
        """the long work (clear.py), done once for each movement: with MEN_CACHE, one that has not changed is not made again"""
        import hashlib, pickle, os
        far=None if loose else s._far; keep=os.environ.get('MEN_CACHE'); f=None
        if keep:
            here=os.path.dirname(os.path.abspath(__file__)); h=hashlib.sha1()
            for n in('clear.py','anatomy.py','envelope.npz'): h.update(open(os.path.join(here,n),'rb').read())
            for a in(D,p,lie)+(blade or ())+tuple(cloth or ()): h.update(b'-' if a is None else np.ascontiguousarray(a).tobytes())
            h.update(repr((s.kit,loop,free,loose,main,far,s.horse)).encode()); d=os.path.join(keep,'clips'); os.makedirs(d,exist_ok=True); f=os.path.join(d,h.hexdigest()+'.pkl')
            if os.path.exists(f):
                D1,p1,o=pickle.load(open(f,'rb')); D[:]=D1; p[:]=p1; return o
        o=s.cl.run(D,p,loop,blade,far,s.kit in SHIELDED and not loose,s.horse,free,main=main,skirt=cloth,ground=not s.horse,lie=lie)
        if f: pickle.dump((D.copy(),p.copy(),{k:o[k] for k in('shield','blade') if k in o}),open(f,'wb'))
        return o
    # each carried thing: (F,3,3), (F,3) where its GRIP goes
    def held(s,D,p,m,tilt=18.,roll=0.):
        g,a,d,n=s.fist(D,p,m); t=np.radians(tilt); F=len(D)
        if m=='r' and s._bl is not None and len(s._bl)==F: return s._bl,g
        return np.stack([basis(a[f]*np.cos(t)+d[f]*np.sin(t),d[f]) for f in range(F)]),g
    def shield(s,D,p):
        if s._sh is not None and len(s._sh[0])==len(D): return s._sh
        return s.cl.strap(D,p)[:2]
    def give(s,m,secs,loop,carry,fix=None,ground='clip',free='',flat=False,loose=False):
        """free: the hands that must stay just where they are; flat: he falls, lies or sits; loose: his hands are empty"""
        m=s.backbone(m,loop); D,p=s.fk(m); s._far=None; s._sh=None; s._bl=None; lie=None; down=flat and not s.horse
        assert s.cl.kit==s.kit,'the outlines of another'
        if ground=='clip': s.ground(D,p)
        elif ground=='each': s.ground(D,p,True)
        if s.horse:
            for sx,m_ in((-1,'l'),(1,'r')): s.cl.leg(D,p,m_,np.array([sx*.435,.985,-.21]),np.array([sx*.75,.25,-1.]),-sx*.16)
        elif not flat and s.kit!='plain': s.cl.eased(D,p,loop,80.)          # no knee so high that it comes out of the skirts
        if down: lie=s.cl.laid(D,p,loop)
        if fix: fix(D,p)
        if down and not loose: s.sprawl(D,p,lie)
        sk=s.hang.skirt(D,p,loop,s.horse,down); left=s.hang.left; cloth=s.hang.cloth(D,p,sk); s.cleared(D,p,loop,free,cloth,lie,loose)
        s._cloth=cloth; W=carry(D,p); W=W+sk+s.hang.cloak(D,p,loop,s.horse,down,sk)+s.hang.side(D,p,loop,s.horse,down,cloth); s.told.append((s.kit,left)); return Clip(D,p,W,secs,loop)
    def again(s,q,carry,fix):
        """a movement made for another weapon, with this one in his hands"""
        D,p=q.D.copy(),q.p.copy(); s._far=None; s._sh=None; s._bl=None
        if fix: fix(D,p)
        sk=s.hang.skirt(D,p,q.loop,s.horse); cloth=s.hang.cloth(D,p,sk); s.cleared(D,p,q.loop,'',cloth); return Clip(D,p,carry(D,p)+sk+s.hang.cloak(D,p,q.loop,s.horse,False,sk)+s.hang.side(D,p,q.loop,s.horse,False,cloth),q.secs,q.loop)
    def sprawl(s,D,p,lie):
        """on the ground he keeps what he holds: the arms fall wide, the weapon flat on the grass along his side"""
        from scipy.ndimage import gaussian_filter1d as gs
        if s.kit in('gun','pipe'): s.reach(D,p,'r',s.chest(p,.36,-.20,-.27),[.06,.93,-.36],w=ss(.55,.05,lie),pole=[.9,-.7,.2],hold=2)          # as he goes down it is still before him, not across his back
        F=len(D); c=p[:,BI['spine_03']]; ax=(p[:,BI['head']]-p[:,BI['pelvis']])*[1,0,1]; l=np.linalg.norm(ax,axis=1); fw=(D[:,BI['spine_03']]@FW)*[1,0,1]; ok=np.flatnonzero(l>.22)
        # the way he lies: while he still stands, the way he will
        ax=ax[ok[np.abs(ok[None]-np.arange(F)[:,None]).argmin(1)]] if len(ok) else fw; ax=ax/np.maximum(np.linalg.norm(ax,axis=1,keepdims=True),1e-6); ax=gs(ax,2.5,axis=0,mode='nearest'); ax=ax/np.maximum(np.linalg.norm(ax,axis=1,keepdims=True),1e-6); lt=np.cross(ax,UP); w=np.maximum(lie-.3,0)+1e-6
        for m in 'rl':
            o='l' if m=='r' else 'r'; g,a,_,_=s.fist(D,p,m); k=lie[:,None]
            # which side of him, which way it points: once for the whole fall
            sd=lt*np.sign((((p[:,BI['upperarm_'+m]]-p[:,BI['upperarm_'+o]])*lt).sum(1)*w).sum()+1e-9); up=np.sign(((a*ax).sum(1)*w).sum()+1e-9)
            board=m=='l' and s.kit in SHIELDED; along=(np.clip(((g-c)*ax).sum(1),-.34,.22) if not board else np.full(F,.06))[:,None]; wide=np.maximum(((g-c)*sd).sum(1),.54 if not board else .74)[:,None]; at=c+ax*along+sd*wide; at[:,1]=.062
            t=ax*up+sd*.22; kw=ss(1.12,.55,c[:,1])[:,None]; kw=np.maximum(k,kw*(lie.max()>.5)); t=a*(1-kw)+t*kw; t=gs(t,1.5,axis=0,mode='nearest'); s.reach(D,p,m,g*(1-k)+at*k,t if m=='r' or s.kit in BOWS else None,hold=2,pole=None)
    def beside(s,D,p,carry):
        """who sits has laid down what he carried: a free place is looked for, on the grass by him"""
        F=len(D); W=carry(D,p); fr=np.arange(0,F,max(1,F//5)); out=[None]*4; R_=lambda t:np.broadcast_to(t,(F,)+np.shape(t)).copy()
        def place(X,flat,sx):
            best=None
            for x in np.arange(.34,1.15,.06):
                for z in(-.05,-.3,-.55,.2,.45):
                    for yaw in np.radians([0,14,-14,30,-30,180,166,194]):
                        y=np.array([np.sin(yaw)*sx,0,-np.cos(yaw)]); R=basis(y,[0,-1,0]) if not flat else np.stack([np.cross(y,[0,-1.,0]),y,[0,-1.,0]],1); q=X@R.T; t=np.array([sx*x,.006-q[:,1].min(),z]); w=q+t; w=np.broadcast_to(w,(len(fr),)+w.shape); d,_=s.cl.deep(D[fr],p[fr],w,C.TRUNK+C.LEGS+('fore_l','hand_l','fore_r','hand_r'),.02); dc,_=C.nearest(w,s._cloth[0][fr],s._cloth[1][fr]); bad=max(float(d.max()),float(dc.max())+.01,0.)+.06*bool(((np.abs(w[0,:,0])<.44)&(w[0,:,2]>.05)).any()); cost=bad*50+x+abs(z)*.4+abs(np.sin(yaw))*.1
                        if best is None or cost<best[0]: best=(cost,R,t,bad)
            return R_(best[1]),R_(best[2])
        bows=s.kit in BOWS; wp=s.cl.get('weapon'); w=place(TOOL if s.kit=='plain' else wp,False,1.); off=s.cl.get('off')
        if bows: b=place(off,False,-1.); return [w,b,b,(W[3][0],W[3][1])]
        sh=place(off,True,-1.) if s.kit in SHIELDED else w
        if s.kit=='throw': return [w,sh,place(rod(-.7,.7,20),False,1.4),w]
        return [w,sh,w,w]
    # -------- bodies shared by more than one weapon: how people really go, wait and strike (living.py)
    def walk(s,F=24): return s.st.cycle('143_32',.4,4,F)
    def run(s,F=20): return s.st.cycle('02_03',0,1.45,F)
    def flight(s,F=18): return s.st.cycle('104_37',0,1.3,F)
    def tote(s,D,p,m,at,ax,k=.5,secs=.9,pole=None,turn=.6,give=.6,lag=.05):
        """what a hand carries in a gait: it hangs at `at` from the chest, goes with the shoulders, keeps the part k of the
        hand's own swing; the thing tips with the forearm (give) and comes a little after"""
        c=BI['spine_03']; f=BI['lowerarm_'+m]; dt=secs/len(D); C_=p[:,c]; g=s.fist(D,p,m)[0]-C_; sw=Lv.late((g-g.mean(0))*k,lag*.5,dt,True); R_=Lv.part(D[:,c]@Lv.mean_rot(D[:,c]).T,turn); T=Lv.part(D[:,f]@Lv.mean_rot(D[:,f]).T,give*k)
        a=Lv.late(Lv.mv(T,Lv.mv(R_,np.broadcast_to(nrm(np.asarray(ax,float)),(len(D),3)))),lag,dt,True); s.reach(D,p,m,C_+Lv.mv(R_,np.broadcast_to(np.asarray(at,float),(len(D),3)))+sw,a,pole=pole,hold=2)
    def poise(s,D,p,m,at,ax,pole=None,turn=.7,k=1.):
        """a guard that lives: the hand keeps its place before a chest that breathes and turns, and follows it softly"""
        c=BI['spine_03']; R_=Lv.part(D[:,c]@Lv.mean_rot(D[:,c]).T,turn); w=np.arange(len(D))/len(D)*2*np.pi; dr=np.stack([.006*np.sin(w*2+1),.008*np.sin(w*3),.007*np.sin(w*2+2.4)],1)*k; ad=np.stack([.030*np.sin(w*2+.6),0*w,.035*np.sin(w*3+1.9)],1)*k
        s.reach(D,p,m,p[:,c]+Lv.mv(R_,np.broadcast_to(np.asarray(at,float),(len(D),3)))+dr,Lv.mv(R_,nrm(np.asarray(ax,float))+ad),pole=pole,hold=2)
    def planted(s,at,ax,pole,m='r',k=.35):
        """a shaft whose butt stands on the ground: the hand rests on it while he sways, and it leans a little with him"""
        def fix(D,p):
            c=BI['spine_03']; d=(p[:,c]-p[:,c].mean(0))*[1,0,1]; at_=np.asarray(at,float)+p[:,0].mean(0)*[1,0,1]+d*k; a=np.asarray(ax,float)+d*k/max(at[1],.3); s.reach(D,p,m,at_,a,pole=pole,hold=2)
        return fix
    # how somebody waits: which recording, from when, for how long
    WAIT={'sword':('139_02',0,7.6),'spear':('139_02',1.6,6),'pike':('139_02',.8,6.6),'pole':('139_02',2.4,5.2),'great':('139_02',0,7),'bow':('139_02',1.2,6.4),'gun':('139_02',.4,7.2),'throw':('139_02',2,5.6),'pipe':('139_02',0,6.4),'plain':('139_02',0,7.6)}
    def wait(s,F=56,amp=1.):
        """at ease: a man who stands and shifts his weight from one leg to the other, and looks about"""
        n,t,secs=s.WAIT[s.kit]; m=s.st.closed(s.st.mo(*s.st.take(n,t,t+secs))); m=m.at(np.arange(F)/F*m.dur); D,p=s.fk(m); s.st.feet(D,p); return s.st.mo(D,p),secs+.4
    def stance(s,base,F=48,amp=.55,t=0,secs=6.):
        """on guard: the same life, less of it, in a stance"""
        return s.st.alive(base,'139_02',t,min(secs,7.7-t),F,amp)
    def body(s,kind,base,F,secs,k=1.):
        """what the body does behind a blow; k: how much of it"""
        c=lambda *a:Lv.curve(F,a); T=dict(
        # down from over the right shoulder: the weight goes back, then forward onto the left foot, hips before shoulders
        cut=dict(pel=[(0,(0,0,0)),(.13,(.045,-.015,.07)),(.23,(.0,-.05,-.10)),(.32,(-.045,-.085,-.215)),(.47,(-.045,-.08,-.21)),(.74,(-.01,-.03,-.06)),(1,(0,0,0))],yaw=[(0,0),(.13,-17),(.24,10),(.32,24),(.46,21),(.76,3),(1,0)],trunk=[(0,0),(.15,-24),(.26,2),(.35,32),(.48,30),(.78,5),(1,0)],bow=[(0,0),(.14,-9),(.26,4),(.35,21),(.48,18),(.78,3),(1,0)],side=[(0,0),(.14,-6),(.34,9),(.5,7),(.8,0),(1,0)],step=[(0,(0,0,0)),(.12,(0,.0,0)),(.20,(0,.065,-.13)),(.28,(-.02,0,-.27)),(.60,(-.02,0,-.27)),(.70,(-.01,.045,-.14)),(.80,(0,0,0)),(1,(0,0,0))],heelr=[(0,0),(.18,6),(.32,36),(.48,34),(.72,8),(.85,0),(1,0)]),
        # back again from the left, across the front: the trunk is a spring let go
        back=dict(pel=[(0,(0,0,0)),(.14,(-.055,-.03,.045)),(.24,(.0,-.055,-.07)),(.33,(.055,-.07,-.16)),(.48,(.055,-.065,-.155)),(.76,(.01,-.02,-.04)),(1,(0,0,0))],yaw=[(0,0),(.14,20),(.25,-4),(.34,-22),(.48,-20),(.78,-3),(1,0)],trunk=[(0,0),(.15,30),(.27,4),(.36,-26),(.48,-26),(.78,-4),(1,0)],bow=[(0,0),(.15,8),(.33,9),(.48,7),(.8,1),(1,0)],side=[(0,0),(.15,6),(.34,-9),(.5,-7),(.8,0),(1,0)],step=[(0,(0,0,0)),(.13,(0,0,0)),(.21,(0,.05,-.09)),(.29,(-.02,0,-.19)),(.60,(-.02,0,-.19)),(.70,(-.01,.035,-.10)),(.80,(0,0,0)),(1,(0,0,0))],heelr=[(0,0),(.2,8),(.33,28),(.5,24),(.72,6),(.85,0),(1,0)]),
        # a thrust: he sinks back on the right leg, and the leg drives him out behind the point
        thrust=dict(pel=[(0,(0,0,0)),(.13,(.03,-.03,.085)),(.23,(.0,-.07,-.12)),(.31,(-.02,-.125,-.30)),(.43,(-.02,-.12,-.295)),(.72,(.0,-.03,-.07)),(1,(0,0,0))],yaw=[(0,0),(.13,-13),(.24,8),(.31,24),(.43,22),(.74,3),(1,0)],trunk=[(0,0),(.14,-16),(.25,4),(.32,24),(.43,22),(.76,3),(1,0)],bow=[(0,0),(.14,-3),(.31,15),(.43,14),(.76,2),(1,0)],step=[(0,(0,0,0)),(.11,(0,0,0)),(.19,(0,.075,-.20)),(.27,(-.02,0,-.41)),(.56,(-.02,0,-.41)),(.67,(-.01,.05,-.20)),(.78,(0,0,0)),(1,(0,0,0))],heelr=[(0,0),(.17,4),(.31,40),(.44,38),(.70,8),(.84,0),(1,0)]),
        # two hands, over the head and down: the whole back goes into it
        chop=dict(pel=[(0,(0,0,0)),(.10,(.01,-.03,.03)),(.19,(.03,.012,.065)),(.28,(.0,-.05,-.12)),(.36,(-.03,-.115,-.235)),(.50,(-.03,-.115,-.235)),(.78,(0,-.03,-.05)),(1,(0,0,0))],yaw=[(0,0),(.18,-15),(.29,4),(.37,16),(.5,15),(.8,2),(1,0)],trunk=[(0,0),(.19,-18),(.30,-2),(.38,18),(.5,17),(.8,3),(1,0)],bow=[(0,0),(.10,4),(.20,-14),(.30,8),(.39,32),(.52,30),(.8,5),(1,0)],step=[(0,(0,0,0)),(.15,(0,0,0)),(.23,(0,.07,-.14)),(.31,(-.02,0,-.29)),(.62,(-.02,0,-.29)),(.72,(-.01,.045,-.14)),(.82,(0,0,0)),(1,(0,0,0))],heelr=[(0,0),(.17,12),(.34,32),(.52,32),(.76,8),(.88,0),(1,0)]),
        # two hands, round from the right: the hips open the way, the shoulders and the arms come after
        sweep=dict(pel=[(0,(0,0,0)),(.16,(.075,-.045,.05)),(.27,(.0,-.07,-.09)),(.36,(-.07,-.085,-.17)),(.50,(-.07,-.08,-.165)),(.78,(-.01,-.02,-.04)),(1,(0,0,0))],yaw=[(0,0),(.15,-28),(.26,4),(.35,36),(.5,38),(.78,6),(1,0)],trunk=[(0,0),(.18,-32),(.29,-8),(.39,34),(.52,40),(.8,6),(1,0)],bow=[(0,0),(.17,8),(.36,13),(.5,9),(.8,2),(1,0)],side=[(0,0),(.17,-7),(.37,8),(.8,0),(1,0)],step=[(0,(0,0,0)),(.15,(0,0,0)),(.23,(0,.06,-.10)),(.31,(-.05,0,-.22)),(.62,(-.05,0,-.22)),(.72,(-.02,.04,-.11)),(.82,(0,0,0)),(1,(0,0,0))],heelr=[(0,0),(.18,0),(.36,38),(.52,40),(.76,8),(.88,0),(1,0)]),
        # a shove or a blow with the butt: short, from the legs
        shove=dict(pel=[(0,(0,0,0)),(.14,(.02,-.045,.06)),(.25,(0,-.05,-.12)),(.32,(-.02,-.06,-.24)),(.44,(-.02,-.06,-.23)),(.74,(0,-.02,-.05)),(1,(0,0,0))],yaw=[(0,0),(.14,16),(.25,-4),(.32,-20),(.45,-18),(.76,-2),(1,0)],trunk=[(0,0),(.15,18),(.27,-4),(.33,-22),(.45,-20),(.77,-2),(1,0)],bow=[(0,0),(.14,6),(.32,16),(.45,14),(.77,2),(1,0)],step=[(0,(0,0,0)),(.12,(0,0,0)),(.20,(0,.06,-.13)),(.28,(-.02,0,-.28)),(.58,(-.02,0,-.28)),(.69,(-.01,.045,-.14)),(.80,(0,0,0)),(1,(0,0,0))],heelr=[(0,0),(.17,4),(.32,30),(.45,28),(.72,6),(.85,0),(1,0)]),
        )[kind]; g=lambda n:None if n not in T else c(*T[n])*k
        return s.st.work(base,F,secs,pel=g('pel'),yaw=g('yaw'),trunk=g('trunk'),bow=g('bow'),side=g('side'),step=g('step'),heel=(None,g('heelr')))
    def way(s,D,p,m,pts,ax,F0=None,pole=None,lag=0.,secs=1.2):
        """the hand along its way, told from where the chest is; the thing it holds turns a moment after"""
        F=len(D); at=Lv.curve(F,pts); a=Lv.curve(F,[(min(1,t+lag*np.sin(np.pi*t)),v) for t,v in ax]); s.reach(D,p,m,p[:,BI['spine_03']]+at,a,pole=pole,hold=2)
    def common(s,carry,left=None):
        """what everybody does alike, whatever he holds"""
        o={}
        F=44; w=np.arange(F)/F*2*np.pi; two=s.kit in('bow','plain')
        # joy comes from the legs: twice he sinks and springs up on his toes, the arm goes up with it, higher the second time
        up=Lv.curve(F,[(.0,.1),(.10,-.55),(.24,1.),(.36,.35),(.50,.1),(.60,-.65),(.75,1.25),(.88,.45)],loop=True); base=s.still(s.clip('cheer-two-arms' if two else 'cheer-one-arms'),1)
        lo=np.minimum(up,0); hi=np.maximum(up,0); ch=s.st.work(base,F,2.1,pel=np.stack([.02*np.sin(w),.125*lo+.045*hi,.03*lo-.02*hi],1),yaw=7*np.sin(w),trunk=9*np.sin(w-.5),bow=-9*lo-8*hi,side=3*np.sin(w-.8),heel=(26*hi,30*hi),look=.6,nod=-7*hi,loop=True)
        def aloft(D,p):
            sh=p[:,BI['spine_03']]; sw=Lv.late(up,.05,2.1/F,True); a_=np.stack([.10+.10*np.sin(w-.6),1+0*w,-.10-.16*np.sin(2*w-.9)],1)
            if s.kit in('spear','pike','pole','throw'): s.reach(D,p,'r',sh+np.stack([.355+0*w,.22+.09*sw,-.27+.02*sw],1),a_*[.4,1,.5]+[-.30,0,0],hold=2,pole=[1.,-.1,.3])       # a shaft goes up beside him
            else: s.reach(D,p,'r',sh+np.stack([.36-.03*sw,.27+.11*sw,-.10-.03*sw],1),a_*[.8,.62,1.]+[-.33,0,-.58],hold=2,pole=[1.,-.2,.2])       # a wrist cannot set a blade in line with the arm: it leans out over his head
        o['cheer']=s.give(ch,2.1,True,carry,aloft)
        # for his life: a real sprint, and a look over the shoulder
        pn=s.flight(); ph=np.arange(pn.F)/pn.F*2*np.pi; pn=pn.turn('head',UP,26+8*np.sin(ph)).turn('neck_01',UP,10).turn('spine_01',RT,-5); o['panic']=s.give(pn,.66,True,carry)
        F=40
        # falls are falls of real people: the legs go from under him and the back comes down after the seat
        def fell(t0,t1,F): m=s.st.mo(*s.st.take('90_18',t0,t1,turn=0.)); m.root[:,[0,2]]-=m.root[0,[0,2]]; return m.at(np.linspace(0,m.dur,F))
        o['back']=s.give(fell(.66,2.1,F),1.5,False,carry,ground=None,flat=True)
        o['front']=s.give(s.clip('death-a').warp([(0,.9),(.30,2.2),(.72,3.6),(1,4.6)],F),1.9,False,carry,ground=None,flat=True)
        o['slump']=s.give(s.clip('death-c').warp([(0,.12),(.55,1.27),(1,2.5)],F),1.5,False,carry,ground=None,flat=True)
        a=fell(.80,1.62,14); n=34; b=s.clip('laytoidle').warp([(0,.25),(.12,.32),(1,1.53)],n); b=b.move([a.root[-1,0]-b.root[0,0],0,a.root[-1,2]-b.root[0,2]]); w=ss(0,.30,np.linspace(0,1,n)); hold=Mo(np.repeat(a.q[-1:],n,0),np.repeat(a.root[-1:],n,0)); c=hold.mix(b,w); q=np.concatenate([a.q,c.q]); r=np.concatenate([a.root,c.root]); r[:,0]*=.3; r[:,2]-=r[-1,2]*ss(.35,1,np.linspace(0,1,len(r)))
        dn=Mo(q,r); o['down']=s.give(dn,2.0,False,carry,ground=None,flat=True)
        def rest(D,p):
            # legs stretched a little, so that the skirts lie on them
            for m,x in(('l',-1),('r',1)): a=p[:,BI['foot_'+m]]+np.array([x*.03,0,-.17]); s.cl.bend(D,p,m,a,np.broadcast_to(np.array([x*.35,1.,0]),a.shape))
            s.cl.laid(D,p,True)
            # the hands on the knees
            for m,x in(('l',-1),('r',1)): h,k=p[:,BI['thigh_'+m]],p[:,BI['calf_'+m]]; s.reach(D,p,m,h*.18+k*.82+np.array([x*.02,.20,0]),None,pole=[x*1.,-.4,.3])
        st_=s.still(s.clip('sit-ground-idle'),1).turn('spine_01',RT,-16).turn('head',RT,8); st_=s.still(st_,48).mix(s.st.alive(st_,'139_02',1.,6.4,48,1.,legs=False),1,UPPER); o['spare']=s.give(st_,7.0,True,lambda D,p:s.beside(D,p,carry),rest,ground=None,flat=True,loose=True)
        return o
    # -------- one hand and a shield: swords, axes, maces, claws
    def sword(s):
        s.arm_with('sword')
        carry=lambda tilt=18.: (lambda D,p:[s.held(D,p,'r',tilt),s.shield(D,p),s.held(D,p,'r',tilt),s.held(D,p,'r',tilt)])
        o=s.common(carry())
        g0=s.still(s.clip('idle-shield'),1); L=[b for b in ARMS if b.endswith('_l')]; P=[.7,-.8,.25]; R0=(.30,-.24,-.30); A0=(-.18,.80,-.56); gd=s.stance(g0,48,.6)
        guard=lambda D,p:s.poise(D,p,'r',R0,A0,P)
        o['ready']=s.give(gd,4.6,True,carry(),guard)
        ez,secs=s.wait(); o['ease']=s.give(ez.mix(s.clip('one-hand-weapon-idle').loop(F=2),.8,L),secs,True,carry(25),lambda D,p:s.poise(D,p,'r',(.27,-.36,-.17),(.10,.62,-.78),[.8,-.7,.4],k=.6))
        o['walk']=s.give(s.walk().mix(g0,.62,L),.88,True,carry(),lambda D,p:s.tote(D,p,'r',(.27,-.30,-.20),(.10,.90,-.42),.5,.88,[.8,-.7,.4]))
        o['run']=s.give(s.run().mix(g0,.70,L),.70,True,carry(),lambda D,p:s.tote(D,p,'r',(.31,-.20,-.20),(.22,.84,-.50),.55,.70,[.8,-.8,.4]))
        F=36
        def wide(v,t0=.14,t1=.34):
            # the shield goes out of the way of the blow, and comes back
            opn=ss(t0,t1,np.linspace(0,1,F))*(1-ss(.56,.9,np.linspace(0,1,F)))
            def f(D,p): g=s.fist(D,p,'l')[0]; s.reach(D,p,'l',g+np.asarray(v)*opn[:,None],None,pole=[-.9,-.5,.1])
            return f
        def blow(kind,secs,pts,ax,off,tilt=18.,k=1.,pole=(.8,-.6,.35)):
            op=wide(off)
            def fix(D,p): s.way(D,p,'r',[(0,R0)]+pts+[(1,R0)],[(0,A0)]+ax+[(1,A0)],pole=np.array(pole),lag=.012); op(D,p)
            return s.give(s.body(kind,g0,F,secs,k),secs,False,carry(tilt),fix,'each')
        o['actA']=blow('cut',1.15,[(.08,(.33,-.02,-.16)),(.16,(.33,.31,.13)),(.235,(.30,.30,-.16)),(.30,(.15,.02,-.52)),(.36,(-.04,-.24,-.44)),(.45,(-.12,-.33,-.30)),(.62,(.10,-.36,-.30)),(.82,(.28,-.28,-.30))],[(.08,(.05,.95,.10)),(.16,(.16,.35,.92)),(.235,(.22,.70,.70)),(.285,(.12,.75,-.62)),(.32,(-.10,.0,-1.)),(.37,(-.45,-.60,-.65)),(.46,(-.75,-.55,-.35)),(.62,(-.45,.05,-.88)),(.82,(-.22,.66,-.66))],[-.20,.05,.03])
        o['actB']=blow('back',1.2,[(.08,(.16,-.14,-.38)),(.17,(-.12,.02,-.33)),(.25,(-.02,.04,-.44)),(.315,(.24,.0,-.52)),(.38,(.47,-.06,-.30)),(.48,(.50,-.10,-.12)),(.66,(.40,-.20,-.22)),(.84,(.31,-.24,-.29))],[(.08,(-.50,.80,-.20)),(.17,(-.80,.48,.36)),(.25,(-.92,.30,-.25)),(.305,(-.35,.10,-.95)),(.35,(.45,.0,-.90)),(.40,(.95,.02,-.10)),(.48,(.88,.20,.45)),(.66,(.45,.80,.05)),(.84,(-.08,.85,-.50))],[-.14,.03,-.05])
        o['actC']=blow('thrust',1.1,[(.08,(.33,-.24,-.12)),(.15,(.35,-.19,.13)),(.235,(.26,-.10,-.22)),(.30,(.10,.03,-.60)),(.41,(.10,.02,-.58)),(.58,(.25,-.16,-.32)),(.80,(.30,-.24,-.30))],[(.08,(-.10,.45,-.90)),(.15,(-.08,.06,-1.)),(.30,(-.05,-.03,-1.)),(.41,(-.05,-.02,-1.)),(.58,(-.12,.35,-.95)),(.80,(-.17,.75,-.62))],[-.10,.0,.02],35.,pole=(.7,-.8,.3))
        o['hit']=s.hurt(g0,carry(),guard)
        o['brace']=s.give(s.stance(g0.mix(s.clip('defend').loop(F=2),.42,None,True).turn('spine_01',RT,-6),48,.35,1.5),4.2,True,carry(),guard)
        return o
    def hurt(s,base,carry,fix=None,F=18,secs=.62):
        """struck: the chest goes first, the head is left behind and whips after it, the knees give, and he finds himself again"""
        sp=lambda hz,d,dl=0.:s.st.spring(F,secs,hz,d,dl)*(1-ss(.72,1,np.linspace(0,1,F))); a,h,k=sp(1.15,.42),sp(1.5,.34,.05),sp(1.1,.5,.03)
        b=s.st.work(base,F,secs,pel=np.stack([.02*a,-.055*k,.085*a],1),yaw=-10*a,trunk=-17*a,bow=-19*a,side=7*a,look=.45,nod=17*sp(2.2,.35)-26*h); return s.give(b,secs,False,carry,fix,'each')

    # -------- small helpers for the poses that are drawn by hand
    def chest(s,p,x,y,z): return p[:,BI['spine_03']]+np.stack([np.broadcast_to(np.asarray(v,float),(len(p),)) for v in(x,y,z)],1)
    def still(s,m,F,f=0): f=int(f*(m.F-1)); return Mo(np.repeat(m.q[f:f+1],F,0),np.repeat(m.root[f:f+1],F,0))
    def beat(s,F,k=1): return np.sin(np.arange(F)/F*2*np.pi*k),np.cos(np.arange(F)/F*2*np.pi*k)
    def keys(s,F,pts):
        """a smooth way through points: [(progress, (x,y,z)), ...]"""
        u=np.linspace(0,1,F); t=np.array([q[0] for q in pts]); v=np.array([q[1] for q in pts],float); o=np.empty((F,v.shape[1]))
        for f in range(F):
            i=min(len(t)-2,max(0,np.searchsorted(t,u[f],'right')-1)); w=ss(t[i],t[i+1],u[f]); o[f]=v[i]*(1-w)+v[i+1]*w
        return o
    def spear(s):
        s.arm_with('spear')
        carry=lambda D,p:[s.held(D,p,'r',0),s.shield(D,p),s.held(D,p,'r',0),s.held(D,p,'r',0)]
        o=s.common(carry); P=[.7,-.7,.5]; g0=s.still(s.clip('idle-shield'),1); L=[b for b in ARMS if b.endswith('_l')]; R0=(.27,-.27,.05); AX=(-.03,.05,-1.); lev=lambda D,p:s.poise(D,p,'r',R0,AX,P,k=.6)
        o['ready']=s.give(s.stance(g0,48,.6,.6),4.8,True,carry,lev)
        ez,secs=s.wait(); o['ease']=s.give(ez.mix(s.clip('idle-subtle').loop(F=2),.6,L),secs,True,carry,s.planted((.36,.99,-.20),(.03,1,-.02),[.8,-.6,.5]))
        o['walk']=s.give(s.walk().mix(g0,.5,L),.88,True,carry,lambda D,p:s.tote(D,p,'r',(.27,-.27,-.20),(.05,1,.08),.5,.88,[.8,-.6,.5],give=.35))
        o['run']=s.give(s.run().mix(g0,.70,L),.70,True,carry,lambda D,p:s.tote(D,p,'r',(.29,-.28,.02),(-.02,.14,-1),.45,.70,P,give=.3))
        F=36
        def jab(k,secs,pts,ax,pole):
            return s.give(s.body('thrust',g0,F,secs,k),secs,False,carry,lambda D,p:s.way(D,p,'r',[(0,R0)]+pts+[(1,R0)],[(0,AX)]+ax+[(1,AX)],pole=np.array(pole)),'each')
        o['actA']=jab(1.,1.1,[(.08,(.31,-.26,.13)),(.15,(.34,-.22,.24)),(.235,(.33,-.13,-.16)),(.30,(.28,-.06,-.50)),(.41,(.28,-.07,-.48)),(.58,(.31,-.20,-.15)),(.80,(.28,-.27,.05))],[(.15,(-.06,.08,-1)),(.235,(-.12,.07,-1)),(.30,(-.18,.05,-1)),(.41,(-.18,.05,-1)),(.60,(-.08,.05,-1))],P)
        o['actB']=jab(.85,1.15,[(.08,(.34,-.02,.10)),(.16,(.36,.29,.14)),(.235,(.32,.30,-.17)),(.305,(.25,.19,-.50)),(.42,(.26,.13,-.46)),(.60,(.31,-.12,-.12)),(.82,(.27,-.27,.05))],[(.08,(-.04,.0,-1)),(.16,(-.06,-.12,-1)),(.305,(-.17,-.28,-1)),(.42,(-.17,-.26,-1)),(.60,(-.04,-.02,-1)),(.82,(-.03,.05,-1))],[.9,-.2,.6])
        o['actC']=o['actA']; o['hit']=s.hurt(g0,carry,lev)
        o['brace']=s.give(s.stance(g0.mix(s.clip('defend').loop(F=2),.42,None,True).turn('spine_01',RT,-6),48,.35,1.5),4.2,True,carry,lambda D,p:s.poise(D,p,'r',(.27,-.25,.06),(-.03,.17,-1),P,k=.4))
        return o
    # -------- both hands on a long shaft
    def shaft(s,far):
        """the weapon lies in the right fist along its thumb; the left one closes on it `far` metres on"""
        def fix(D,p,at,ax,far=far,pr=(.7,-.6,.5),pl=(-.7,-.7,.1),w=1.,wl=1.):
            s.reach(D,p,'r',at,ax,pole=np.array(pr),hold=2,w=w); s._far=far; g,a,_,_=s.fist(D,p,'r'); s.reach(D,p,'l',g+a*np.reshape(far,(-1,1)),a,pole=np.array(pl),hold=2,w=wl)
        return fix
    def pike(s):
        s.arm_with('pike')
        carry=lambda D,p:[s.held(D,p,'r',0)]*4; o=s.common(carry); hold=s.shaft(.44); g0=s.still(s.still(s.clip('spear-thrust'),1).mix(s.clip('idle-a').loop(F=2),.25),1)
        AX=(-.13,.035,-1.); R0=(.29,-.19,.07); on=s.both(hold)
        o['ready']=s.give(s.stance(g0,48,.5,.3),5.0,True,carry,on(R0,AX))
        ez,secs=s.wait(); o['ease']=s.give(ez,secs,True,carry,s.planted((.33,1.18,-.22),(.01,1,-.01),[.8,-.6,.4],k=.3))
        o['walk']=s.give(s.walk(),.88,True,carry,lambda D,p:s.tote(D,p,'r',(.22,-.21,-.25),(-.02,1,.13),.32,.88,[.8,-.7,.2],give=.22))
        o['run']=s.give(s.run(),.70,True,carry,s.both(hold,far=.42,k=.35)((.26,-.30,-.06),(-.14,.66,-.72)))
        F=36
        # the rear hand drives the pike through the front one, which only guides it: the shaft runs forward in the fist
        run_=Lv.curve(F,[(0,.44),(.15,.46),(.235,.42),(.305,.33),(.43,.33),(.66,.42),(1,.44)])
        def jab(k,secs,pts,ax): return s.give(s.body('thrust',g0,F,secs,k),secs,False,carry,s.way2(hold,[(0,R0)]+pts+[(1,R0)],[(0,AX)]+ax+[(1,AX)],far=run_),'each')
        o['actA']=jab(.85,1.15,[(.08,(.30,-.19,.11)),(.16,(.31,-.18,.14)),(.235,(.29,-.14,-.03)),(.305,(.24,-.10,-.24)),(.43,(.24,-.11,-.23)),(.62,(.28,-.17,.0))],[(.16,(-.13,.05,-1)),(.305,(-.12,.02,-1)),(.43,(-.12,.03,-1))])
        o['actB']=jab(.75,1.2,[(.08,(.31,-.11,.11)),(.16,(.32,-.06,.14)),(.24,(.29,.0,-.04)),(.31,(.25,.05,-.22)),(.44,(.25,.04,-.21)),(.64,(.28,-.12,.0))],[(.16,(-.13,-.02,-1)),(.31,(-.13,-.14,-1)),(.44,(-.13,-.12,-1)),(.70,(-.13,.02,-1))]); o['actC']=o['actA']
        o['hit']=s.hurt(g0,carry,on(R0,AX))
        low=s.still(s.clip('two-hand-blast'),1,.5).mix(s.clip('idle-a').loop(F=2),.12).turn('spine_01',RT,9).turn('neck_01',RT,8)          # low, but with his face to the enemy
        low=s.still(s.clip('two-hand-blast'),2,.5).mix(s.still(s.clip('idle-a'),2),.12).turn('spine_01',RT,9).turn('neck_01',RT,8)
        o['brace']=s.give(s.stance(s.still(low,1),48,.35,1.2),4.4,True,carry,s.both(hold,k=.2)((.33,-.38,.04),(-.13,.17,-1)))
        return o
    def both(s,hold,far=None,pr=None,pl=None,k=.5):
        """two hands on a shaft while he stands or goes: it hangs from the shoulders, sways with them, tips a little late"""
        kw={a:b for a,b in(('far',far),('pr',pr),('pl',pl)) if b is not None}
        def at(R,A):
            def fix(D,p):
                c=BI['spine_03']; F=len(D); T=Lv.part(D[:,c]@Lv.mean_rot(D[:,c]).T,.65); w=np.arange(F)/F*2*np.pi; v=np.gradient(np.r_[p[-1:,c,1],p[:,c,1],p[:1,c,1]])[1:-1]*F; a=Lv.mv(T,np.broadcast_to(nrm(np.asarray(A,float)),(F,3)))+np.stack([.02*np.sin(w+.7),0*w,-v*.25*k],1); a=Lv.late(a,.06,1.2/F if F<30 else .1,True)
                hold(D,p,p[:,c]+Lv.mv(T,np.broadcast_to(np.asarray(R,float),(F,3)))+np.stack([.004*np.sin(w*2),-v*.06*k+.006*np.sin(w*2+1),.005*np.sin(w*3)],1),a,**kw)
            return fix
        return at
    def way2(s,hold,pts,ax,**kw):
        def fix(D,p): F=len(D); hold(D,p,p[:,BI['spine_03']]+Lv.curve(F,pts),Lv.curve(F,ax,soft=.6),**kw)
        return fix
    def swung(s,far,tall,rest,R0,A0,low):
        """R0, A0: where the right fist is on guard, from the chest, and the way of the shaft; low: the same when he stands fast"""
        carry=lambda D,p:[s.held(D,p,'r',0)]*4; o=s.common(carry); hold=s.shaft(far); g0=s.still(s.still(s.clip('two-handed-overhead-slam'),2).mix(s.still(s.clip('idle-a'),2),.18),1); on=s.both(hold); long=rest=='ground'
        o['ready']=s.give(s.stance(g0,48,.6,.9),4.7,True,carry,on(R0,A0))
        ez,secs=s.wait(); o['ease']=s.give(ez,secs,True,carry,s.planted((.35,tall,-.21),(.02,1,-.02),[.8,-.6,.4]) if long else (lambda D,p:s.poise(D,p,'r',(.24,-.26,-.24),(.07,1,-.05),[.8,-.7,.2],k=.7)))
        o['walk']=s.give(s.walk(),.88,True,carry,(lambda D,p:s.tote(D,p,'r',(.23,-.22,-.26),(.04,1,-.04),.35,.88,[.8,-.7,.2],give=.3)) if long else s.both(hold,k=.4)((.12,-.20,-.34),(.42,.86,-.26)))
        o['run']=s.give(s.run(),.70,True,carry,s.both(hold,k=.5)((.17,-.10,-.33),(.52,.80,-.28)))
        F=38
        def blow(kind,secs,pts,ax,k=1.): return s.give(s.body(kind,g0,F,secs,k),secs,False,carry,s.way2(hold,[(0,R0)]+pts+[(1,R0)],[(0,A0)]+ax+[(1,A0)],pr=(.8,-.5,.4),pl=(-.8,-.6,.2)),'each')
        o['actA']=blow('chop',1.3,[(.09,(.20,.02,-.30)),(.19,(.17,.36,-.03)),(.275,(.13,.36,-.26)),(.335,(.05,.10,-.55)),(.39,(.02,-.16,-.54)),(.52,(.01,-.24,-.47)),(.70,(.10,-.24,-.40)),(.86,(R0[0],R0[1]-.02,R0[2]))],[(.09,(.30,.95,-.05)),(.19,(.32,.55,.78)),(.275,(.18,.90,.30)),(.33,(.05,.45,-.90)),(.38,(-.05,-.22,-1.)),(.52,(-.08,-.36,-.93)),(.70,(.02,.15,-1.)),(.86,(A0[0]*.8,A0[1]*.85,A0[2]*1.15))])
        o['actB']=blow('sweep',1.3,[(.08,(.24,-.12,-.30)),(.18,(.37,-.02,.02)),(.275,(.34,.02,-.24)),(.335,(.14,-.01,-.50)),(.40,(-.10,-.04,-.47)),(.52,(-.20,-.04,-.36)),(.70,(-.02,-.14,-.42)),(.88,(R0[0],R0[1],R0[2]))],[(.08,(.62,.78,.10)),(.18,(.74,.42,.55)),(.275,(.96,.20,-.10)),(.33,(.50,.05,-.88)),(.385,(-.42,.0,-.92)),(.44,(-.90,.10,-.42)),(.53,(-.95,.25,-.15)),(.70,(-.40,.72,-.60)),(.88,(A0[0]*.8,A0[1],A0[2]))])
        o['actC']=blow('thrust',1.2,[(.08,(.24,-.19,-.30)),(.16,(.30,-.18,-.15)),(.24,(.29,-.11,-.36)),(.305,(.24,-.05,-.54)),(.43,(.24,-.06,-.52)),(.64,(.22,-.14,-.44))],[(.08,(.25,.55,-.80)),(.16,(-.06,.20,-1.)),(.305,(-.20,.06,-1)),(.43,(-.20,.08,-1)),(.66,(.18,.45,-.88))],.8)
        o['hit']=s.hurt(g0,carry,on(R0,A0))
        o['brace']=s.give(s.stance(s.still(s.still(g0,2).mix(s.still(s.clip('two-hand-blast'),2,.5),.4),1),48,.35,1.4),4.3,True,carry,s.both(hold,k=.2)(*low))
        return o
    def pole(s): s.arm_with('pole'); return s.swung(-.34,1.22,'ground',(.17,-.16,-.44),[.55,.78,-.30],((.18,-.20,-.47),[.55,.70,-.45]))
    def great(s): s.arm_with('great'); return s.swung(-.17,1.0,'shoulder',(.13,-.19,-.38),[.05,.74,-.60],((.10,-.22,-.43),[.10,.52,-.85]))

    # -------- the bow in the left hand, the string to the cheek
    BRACE=.16
    def bowed(s,p_nock=None,seen=None,low=0.):
        """bow in the left fist; the nock on the string or in the right fingers (p_nock 0..1); the arrow
        in the quiver (seen 0), in the fingers (.5) or on the string (1)"""
        def carry(D,p):
            F=len(D); g,a,d,n=s.fist(D,p,'l'); gr,ar,dr,_=s.fist(D,p,'r'); pn=np.broadcast_to(np.asarray(0. if p_nock is None else p_nock,float),(F,)); sn=np.broadcast_to(np.asarray(0. if seen is None else seen,float),(F,))
            RB=[];TB=[];TN=[];RA=[];TA=[]
            for f in range(F):
                tn0=None; to=nrm(d[f]*.8+(FW*.6)); X=basis(a[f],to); rest=g[f]+X[:,2]*s.BRACE; fing=gr[f]+dr[f]*.03; tn=rest*(1-pn[f])+fing*pn[f]
                if pn[f]>.02:
                    X2=basis(a[f],g[f]-tn); X=Slerp([0,1],Ro.from_matrix(np.stack([X,X2])))([min(1,pn[f]*2)]).as_matrix()[0]; rest=g[f]+X[:,2]*s.BRACE; tn=rest*(1-pn[f])+fing*pn[f]
                RB.append(X);TB.append(g[f]);TN.append(tn)
                sh=p[f,BI['spine_03']]; S=D[f,BI['spine_03']]; H_=D[f,0]; qv=(basis(H_@[-.112,.39,-.05],H_@[1.,0,0]),p[f,0]+H_@(np.array([.385,.70,.215])-s.r.pos[0])) if s.kit=='horsebow' else (basis(S@[.28,1,.12],S@[0,0,1.]),sh+S@np.array([.10,-.22,.19])); on=(basis(g[f]+X[:,0]*.018-tn,[0,1,0]),tn); inh=(basis(-dr[f]*.3+[0,-1,-.15] if sn[f]<.35 else g[f]-fing,[1,0,0]),fing)
                k=sn[f]; A,Bq,w=(qv,inh,ss(0,.12,k)) if k<.5 else (inh,on,ss(.5,1,k)); RA.append(Slerp([0,1],Ro.from_matrix(np.stack([A[0],Bq[0]])))([float(w)]).as_matrix()[0]); TA.append(A[1]*(1-w)+Bq[1]*w)
            RB=np.stack(RB); return [s.held(D,p,'r',10),(RB,np.stack(TB)),(RB,np.stack(TN)),(np.stack(RA),np.stack(TA))]
        return carry
    def archer(s,legs,seat=False):
        """the upper half of whoever draws a bow, on foot or in the saddle"""
        o={}; pull=s.clip('bow-pull'); full=s.clip('bow-pull-hold'); rel=s.clip('bow-release'); U=[b for b in UPPER]
        nocked=lambda D,p:None; F=48
        rd=s.still(legs(F,None).mix(s.still(pull,F,.27),1,U).turn('spine_01',UP,12),1); rd=s.still(rd,F).mix(s.stance(rd,F,.5,.6),1) if not seat else s.still(rd,F).mix(s.st.alive(rd,'139_02',.6,6.,F,.4,legs=False),1,U)
        o['ready']=(rd,4.8,True,s.bowed(.12,1.),nocked)
        # the draw: the bow arm goes out and the back opens; the last of it is the slowest
        F=24; u=np.linspace(0,1,F); g=Lv.curve(F,[(0,0),(.12,.03),(.55,.84),(.78,.97),(1,1)]); w=legs(F,'draw').mix(pull.warp([(0,.27*2.5),(.60,1.30),(1,1.5)],F),1,U).turn('spine_01',UP,12-30.6*g); w=w.turn('spine_02',RT,4*g); o['actC']=(w,1.1,False,s.bowed(.12+.88*g,1.),None)
        F=52; u=np.linspace(0,1,F); jerk=s.st.spring(F,2.4,1.6,.45); a=s.still(full,F).mix(rel.warp([(0,0),(.07,.22),(.16,.6),(1,1.)],F),ss(0,.05,u)); b=s.still(pull,F,.27); w=ss(.14,.30,u); m=legs(F,'loose').mix(a.mix(b,w),1,U).turn('spine_01',UP,-18.6+30.6*w+5*jerk).turn('spine_02',RT,4*(1-ss(0,.12,u))-3*jerk).turn('head',RT,-9*ss(.24,.40,u)*(1-ss(.66,.84,u))).turn('head',UP,-14*ss(.24,.36,u)*(1-ss(.50,.66,u)))
        way=s.keys(F,[(0,(0,0,0)),(.14,(0,0,0)),(.30,(.20,.20,.06)),(.38,(.19,.22,.10)),(.46,(.22,.34,-.04)),(.60,(.10,.06,-.36)),(.68,(.02,.02,-.42)),(1,(0,0,0))]); k=ss(.12,.26,u)*(1-ss(.68,.80,u))
        def fetch(D,p):
            at=p[:,BI['spine_03']]+np.einsum('fij,fj->fi',D[:,BI['spine_03']],way); s.reach(D,p,'r',at,None,w=k,pole=np.array([.9,.1,.5]))
        seen=np.where(u<.34,0,np.where(u<.40,.12*ss(.34,.40,u)*4,.5))*1.0; seen=np.where(u>.58,.5+.5*ss(.58,.70,u),seen); seen=np.where((u>=.40)&(u<=.58),.45,seen)
        o['actA']=(m,2.4,False,s.bowed(np.where(u<.01,1.,0)+.12*ss(.72,.9,u),seen),fetch)
        return o
    def bow(s):
        s.arm_with('bow')
        l0=s.still(s.still(s.clip('bow-pull-hold'),2).mix(s.still(s.clip('idle-a'),2),.25,LEGS),1)
        def legs(F,what):
            # the weight goes onto both feet as he draws, and rocks when the string is gone
            if what is None: return s.still(l0,F)
            u=np.linspace(0,1,F); k=ss(0,.6,u) if what=='draw' else 1-ss(.10,.34,u); j=0*u if what=='draw' else s.st.spring(F,2.4,1.6,.45); return s.st.work(l0,F,2.,pel=np.stack([0*u,-.022*k-.01*j,.030*k+.025*j],1),bow=-3*k-2*j,look=0.)
        o=s.common(s.bowed(0,0)); U=s.archer(legs)
        for k,(m,secs,loop,carry,fix) in U.items(): o[k]=s.give(m,secs,loop,carry,fix,'each','lr')
        ez,secs=s.wait(); o['ease']=s.give(ez,secs,True,s.bowed(0,0),s.planted((-.30,.98,-.20),(.05,1,-.12),[-.8,-.6,.4],'l'))
        o['walk']=s.give(s.walk(),.88,True,s.bowed(0,0),lambda D,p:s.tote(D,p,'l',(-.27,-.36,-.13),(.05,.80,-.60),.55,.88,[-.8,-.7,.4]))
        o['run']=s.give(s.run(),.70,True,s.bowed(0,0),lambda D,p:s.tote(D,p,'l',(-.28,-.30,-.14),(.05,.62,-.78),.55,.70,[-.8,-.7,.4]))
        F=34; g1=s.still(legs(2,None).mix(s.still(s.clip('bow-pull'),2,.27),1,UPPER),1); K=s.clip('kick-front'); kp=1-ss(0,.12,np.linspace(0,1,F))*(1-ss(.8,1,np.linspace(0,1,F))); o['actB']=s.give(K.warp([(0,0),(.30,K.dur*.42),(1,K.dur)],F).mix(g1,kp).mix(g1,.6,ARMS),1.1,False,s.bowed(0,0),None,'each')
        o['hit']=s.hurt(g1,s.bowed(.0,0)); o['brace']=o['ready']
        return o
    # -------- the crossbow and the gun: the right hand on the stock, the left under it
    def shot(s,legs,far=.34):
        """aim, loose and load; returns pieces as archer() does. The string stands 1 drawn, 0 let go"""
        o={}; hold=s.shaft(far)
        def stock(cocked=1.,bolt=1.):
            def carry(D,p):
                F=len(D); X,t=s.held(D,p,'r',0); c=np.broadcast_to(np.asarray(cocked,float),(F,))
                # the top of the stock looks up
                X=np.stack([basis(X[f][:,1],[0,-1,0]) for f in range(F)]); return [(X,t),(X,t),(X,t+X[:,:,1]*(.17*(1-c))[:,None]),(X,t-X[:,:,1]*(.0)*1)]
            return carry
        F=48; aim=s.clip('rifle-fire'); port=s.clip('rifle-idle'); U=UPPER; on=s.both(hold,pr=(.9,-.35,.3),pl=(-.4,-1,.1)); pp=(.9,-.35,.3); pl=(-.4,-1,.1)
        AIM=(.115,.01,-.13); PORT=(.17,-.20,-.17); AX0=[-.30,.30,-.90]; AX1=[-.03,.02,-1]
        rd=s.still(legs(2,None).mix(s.still(port,2),1,U),1); o['ready']=(s.stance(rd,F,.5,.2) if s.kit=='gun' else s.still(rd,F).mix(s.st.alive(rd,'139_02',.6,6.,F,.4,legs=False),1,U),4.6,True,stock(),on(PORT,AX0))
        F=20; u=np.linspace(0,1,F); k=ss(.05,.6,u); m=legs(F,'aim').mix(s.still(port,F).mix(s.still(aim,F),k),1,U).turn('head',[0,0,1],6*k); w=s.keys(F,[(0,PORT),(.05,PORT),(.6,AIM),(1,AIM)]); ax=s.keys(F,[(0,AX0),(.05,AX0),(.6,AX1),(1,AX1)])
        o['actC']=(m,1.0,False,stock(),lambda D,p,w=w,ax=ax:hold(D,p,s.chest(p,*w.T),ax,pr=pp,pl=pl))
        F=48; u=np.linspace(0,1,F); L=(.12,-.36,-.26); AL=[-.12,.55,-.82]; kick=ss(0,.03,u)*(1-ss(.03,.14,u))
        w=s.keys(F,[(0,AIM),(.12,AIM),(.30,L),(.74,L),(1,PORT)]); w[:,2]+=.09*kick; w[:,1]+=.02*kick; ax=s.keys(F,[(0,AX1),(.12,AX1),(.30,AL),(.74,AL),(1,AX0)]); ax[:,1]+=.16*kick
        jolt=s.st.spring(F,2.6,1.5,.5); m=legs(F,'fire').mix(s.still(aim,F).mix(s.clip('rifle-reload').warp([(0,0),(.2,.2),(.8,2.2),(1,2.7)],F),ss(.12,.3,u)),1,U).turn('spine_01',RT,-7*ss(.15,.35,u)*(1-ss(.7,.9,u))+9*jolt).turn('spine_03',UP,-7*jolt).turn('head',RT,-10*ss(.2,.36,u)*(1-ss(.68,.86,u))-6*jolt)
        off=ss(.26,.36,u)*(1-ss(.70,.82,u)); pullk=ss(.36,.42,u)*(1-ss(.60,.66,u)); hand=s.keys(F,[(0,(0,.34,0)),(.32,(0,.34,0)),(.42,(.0,.47,.04)),(.56,(0,.16,.06)),(.62,(.0,.16,.06)),(.72,(0,.38,.05)),(.82,(0,.34,0)),(1,(0,.34,0))])
        def load(D,p,w=w,ax=ax):
            s.reach(D,p,'r',s.chest(p,*w.T),ax,pole=np.array(pp),hold=2); g,a,_,_=s.fist(D,p,'r'); up=np.stack([basis(a[f],[0,-1,0])[:,2] for f in range(len(D))]); s.reach(D,p,'l',g+a*hand[:,1:2]*(far/.34)+up*hand[:,2:3],a,pole=np.array(pl),hold=2,w=1)
        ck=np.where(u<.01,1.,1-ss(0,.035,u)); ck=np.maximum(ck,ss(.44,.57,u)); o['actA']=(m,2.6,False,stock(ck),load)
        return o,stock,hold,PORT,AX0,pp,pl
    def gun(s):
        s.arm_with('gun')
        l0=s.still(s.still(s.clip('rifle-idle'),2).mix(s.still(s.clip('idle-a'),2),.25,LEGS),1)
        def legs(F,what):
            # he leans into the stock, the shot rocks him onto the back foot, and he loads on that
            if what is None: return s.still(l0,F)
            u=np.linspace(0,1,F); k=ss(.05,.7,u) if what=='aim' else 1-ss(.12,.36,u); j=0*u if what=='aim' else s.st.spring(F,2.6,1.4,.5); r=0*u if what=='aim' else ss(.18,.42,u)*(1-ss(.70,.95,u)); return s.st.work(l0,F,2.,pel=np.stack([.03*r,-.03*k-.02*r-.012*j,-.035*k+.045*j+.035*r],1),yaw=-6*r,look=0.)
        U,stock,hold,PORT,AX0,pp,pl=s.shot(legs); o=s.common(stock())
        for k,(m,secs,loop,carry,fix) in U.items(): o[k]=s.give(m,secs,loop,carry,fix,'each')
        AS=(.0,.95,-.31); ez,secs=s.wait(); o['ease']=s.give(ez,secs,True,stock(),lambda D,p:s.poise(D,p,'r',(.27,-.29,-.27),AS,[.8,-.8,.1],k=.6)); o['walk']=s.give(s.walk(),.88,True,stock(),lambda D,p:s.tote(D,p,'r',(.27,-.29,-.27),AS,.30,.88,[.8,-.8,.1],give=.25))
        o['run']=s.give(s.run(),.70,True,stock(),s.both(hold,pr=pp,pl=pl,k=.5)((.17,-.24,-.20),(-.55,.62,-.60)))
        g1=s.still(legs(2,None).mix(s.still(s.clip('rifle-idle'),2),1,UPPER),1); F=34
        o['actB']=s.give(s.body('shove',g1,F,1.15),1.15,False,stock(),s.way2(hold,[(0,PORT),(.08,(.22,-.12,-.10)),(.16,(.26,-.05,.03)),(.24,(.14,.02,-.28)),(.31,(.02,.06,-.50)),(.44,(.04,.04,-.47)),(.70,(.15,-.15,-.24)),(1,PORT)],[(0,AX0),(.16,(-.25,.85,-.45)),(.24,(-.65,.70,-.25)),(.31,(-.85,.50,.12)),(.44,(-.80,.55,.05)),(.70,(-.45,.45,-.75)),(1,AX0)],pr=pp,pl=pl),'each')
        o['hit']=s.hurt(g1,stock(),lambda D,p:hold(D,p,s.chest(p,*PORT),AX0,pr=pp,pl=pl)); o['brace']=o['ready']
        return o
    # -------- javelins, slings, pots of fire: the arm drawn back and let fly
    def throw(s):
        s.arm_with('throw')
        def carry(back=0.,tilt=0.):
            def c(D,p):
                F=len(D); X,t=s.held(D,p,'r',tilt); gl,al,dl,nl=s.fist(D,p,'l'); b=np.broadcast_to(np.asarray(back,float),(F,)); X=X.copy(); t=t.copy()
                for f in range(F):
                    if b[f]>0:
                        Y=basis(al[f],dl[f]); X[f]=Slerp([0,1],Ro.from_matrix(np.stack([X[f],Y])))([b[f]]).as_matrix()[0]; t[f]=t[f]*(1-b[f])+gl[f]*b[f]
                # what the left hand holds: a small shield on the arm, the spare javelins in the fist
                return [(X,t),s.shield(D,p),(np.stack([basis(al[f],dl[f]) for f in range(F)]),gl),(X,t)]
            return c
        o=s.common(carry()); L=[b for b in ARMS if b.endswith('_l')]; g0=s.still(s.still(s.clip('idle-a'),2).mix(s.still(s.clip('idle-shield'),2),.45,LEGS+['pelvis'],True).mix(s.still(s.clip('idle-shield'),2),.7,L),1); H=(-.06,.10,-1.); P=[.9,-.3,.5]; R0=(.34,.13,.05)
        up=lambda D,p:s.poise(D,p,'r',R0,H,P,k=.8)
        o['ready']=s.give(s.stance(g0,48,.6,1.1),4.7,True,carry(),up)
        ez,secs=s.wait(); o['ease']=s.give(ez.mix(s.clip('idle-subtle').loop(F=2),.5,L),secs,True,carry(),s.planted((.34,1.02,-.20),(.03,1,-.03),[.8,-.6,.5]))
        o['walk']=s.give(s.walk().mix(g0,.35,L),.88,True,carry(),lambda D,p:s.tote(D,p,'r',(.27,-.25,-.22),(.05,1,-.06),.5,.88,[.8,-.7,.3],give=.35))
        o['run']=s.give(s.run().mix(g0,.35,L),.70,True,carry(),lambda D,p:s.tote(D,p,'r',(.35,.13,.03),(-.06,.20,-1),.35,.70,P,give=.2))
        # the throw: the weight sinks onto the back leg, the other arm points the way; then the left foot comes down, and
        # hips, chest, elbow and hand follow one another like a whip, and the back leg comes through
        F=22; c=lambda *a:Lv.curve(F,a); b1=s.st.work(g0,F,.95,pel=c((0,(0,0,0)),(.65,(.05,-.05,.13)),(1,(.055,-.055,.14))),yaw=c((0,0),(.65,-22),(1,-24)),trunk=c((0,0),(.2,-4),(.75,-30),(1,-33)),bow=c((0,0),(.75,-13),(1,-15)),side=c((0,0),(1,-5)),step=c((0,(0,0,0)),(.35,(0,0,0)),(1,(0,.05,-.10))))
        o['actC']=s.give(b1,.95,False,carry(),lambda D,p:(s.way(D,p,'r',[(0,R0),(.35,(.36,.13,.20)),(.75,(.40,.15,.35)),(1,(.40,.15,.37))],[(0,H),(.6,(-.10,.18,-1)),(1,(-.10,.21,-1))],pole=[.9,-.2,.6]),s.reach(D,p,'l',s.fist(D,p,'l')[0]*(1-ss(.1,.8,np.linspace(0,1,F)))[:,None]+s.chest(p,-.12,.10,-.52)*ss(.1,.8,np.linspace(0,1,F))[:,None],None,pole=[-.9,-.5,.1])),'each')
        F=48; c=lambda *a:Lv.curve(F,a,soft=.6); b2=s.st.work(g0,F,2.2,pel=c((0,(.055,-.055,.14)),(.05,(.0,-.07,-.05)),(.10,(-.04,-.09,-.24)),(.20,(-.05,-.10,-.31)),(.36,(-.03,-.05,-.20)),(.60,(0,-.01,-.03)),(1,(0,0,0))),yaw=c((0,-24),(.045,-6),(.09,20),(.18,34),(.34,18),(.6,0),(1,0)),trunk=c((0,-33),(.05,-24),(.10,14),(.17,34),(.32,22),(.6,0),(1,0)),bow=c((0,-15),(.05,-10),(.11,16),(.19,31),(.34,17),(.6,1),(1,0)),side=c((0,-5),(.10,8),(.30,3),(.6,0),(1,0)),step=c((0,(0,.05,-.10)),(.05,(-.02,0,-.32)),(.30,(-.02,0,-.32)),(.38,(-.01,.05,-.16)),(.46,(0,0,0)),(1,(0,0,0))),heel=(None,c((0,6),(.06,30),(.13,48),(.26,44),(.42,6),(.5,0),(1,0))))
        gone=ss(.075,.10,np.linspace(0,1,F))*(1-ss(.46,.52,np.linspace(0,1,F))); lk=np.linspace(0,1,F)
        def fling(D,p):
            s.way(D,p,'r',[(0,(.40,.15,.37)),(.045,(.36,.24,.16)),(.085,(.22,.30,-.40)),(.125,(.08,.02,-.57)),(.19,(-.10,-.28,-.42)),(.30,(-.12,-.22,-.33)),(.42,(-.10,-.15,-.34)),(.50,(-.10,-.14,-.34)),(.72,(.27,-.05,-.12)),(1,R0)],[(0,(-.10,.21,-1)),(.06,(-.08,.12,-1)),(.09,(-.05,-.05,-1)),(.14,(-.1,-.5,-.8)),(.40,(.1,.9,-.3)),(.52,(.1,.9,-.3)),(.76,(-.06,.12,-1)),(1,H)],pole=[.9,-.3,.4])
            k=(1-ss(.0,.10,lk))[:,None]; g=s.fist(D,p,'l')[0]; s.reach(D,p,'l',g*(1-k)+s.chest(p,-.12,.10,-.52)*k,None,pole=[-.9,-.5,.1])
        o['actA']=s.give(b2,2.2,False,carry(gone),fling,'each')
        sp=s.spear_strike(g0,R0,H); o['actB']=s.give(sp[0],1.1,False,carry(),sp[1],'each')
        o['hit']=s.hurt(g0,carry(),up); o['brace']=o['ready']
        return o
    def spear_strike(s,g0,R0,H):
        F=36; return s.body('thrust',g0,F,1.1,.85),lambda D,p:s.way(D,p,'r',[(0,R0),(.08,(.35,.18,.11)),(.16,(.36,.28,.15)),(.235,(.32,.29,-.17)),(.305,(.25,.17,-.50)),(.42,(.26,.12,-.46)),(.62,(.32,.11,-.10)),(1,R0)],[(0,H),(.16,(-.06,-.10,-1)),(.305,(-.17,-.26,-1)),(.42,(-.17,-.24,-1)),(.7,(-.06,.05,-1)),(1,H)],pole=[.9,-.2,.6])
    def pipe(s):
        s.arm_with('pipe')
        carry=lambda D,p:[s.held(D,p,'r',0)]*4; o=s.common(carry); hold=s.shaft(.26); F=48; g0=s.still(s.still(s.clip('rifle-idle'),2).mix(s.still(s.clip('idle-a'),2),.4),1); gd=s.stance(g0,F,.6,.9); on=s.both(hold,pr=(.9,-.5,.3),pl=(-.6,-1,.1)); LO=(.14,-.16,-.22); LA=[-.30,.45,-.85]
        def mouth(p,x=.035,y=.045,z=-.135): return p[:,BI['head']]+[x,y,z]
        o['ready']=s.give(gd,4.6,True,carry,on(LO,LA))
        ez,secs=s.wait(); o['ease']=s.give(ez,secs,True,carry,lambda D,p:s.poise(D,p,'r',(.26,-.32,-.16),(.03,1,-.10),[.8,-.6,.5]))
        o['walk']=s.give(s.walk(),.88,True,carry,lambda D,p:s.tote(D,p,'r',(.26,-.27,-.22),(.05,1,-.06),.5,.88,[.8,-.7,.3],give=.4)); o['run']=s.give(s.run(),.70,True,carry,s.both(hold,pr=(.9,-.5,.3),pl=(-.6,-1,.1),k=.5)((.17,-.24,-.20),(-.55,.62,-.60)))
        def to(F,k,extra=0.):
            def fix(D,p):
                a=s.chest(p,*LO); b=mouth(p); at=a*(1-k[:,None])+b*k[:,None]; ax=np.array(LA)*(1-k[:,None])+np.array([-.02,.10,-1])*k[:,None]; hold(D,p,at,ax,pr=(.9,-.5,.3),pl=(-.6,-1,.1))
            return fix
        F=20; u=np.linspace(0,1,F); o['actC']=s.give(s.st.work(g0,F,1.,bow=-7*ss(.1,.9,u),pel=np.stack([0*u,-.015*ss(.1,.8,u),.02*ss(.1,.8,u)],1)),1.0,False,carry,to(F,ss(.05,.6,u)))
        F=40; u=np.linspace(0,1,F); puff=ss(0,.03,u)*(1-ss(.05,.14,u)); o['actA']=s.give(s.st.work(g0,F,2.2,bow=-7*(1-ss(0,.05,u))+13*puff+3*ss(.1,.3,u)*(1-ss(.4,.8,u)),pel=np.stack([0*u,-.015*(1-ss(.1,.4,u)),.02*(1-ss(0,.06,u))-.02*puff],1),nod=5*puff),2.2,False,carry,to(F,1-ss(.18,.45,u)))
        F=36; o['actB']=s.give(s.body('thrust',g0,F,1.1,.8),1.1,False,carry,s.way2(hold,[(0,LO),(.15,(.27,-.20,.10)),(.235,(.22,-.12,-.20)),(.30,(.12,-.02,-.50)),(.42,(.12,-.03,-.48)),(.65,(.15,-.13,-.27)),(1,LO)],[(0,LA),(.15,(-.10,.10,-1)),(.30,(-.05,.0,-1)),(.42,(-.05,.02,-1)),(.7,(-.24,.36,-.9)),(1,LA)],pr=(.9,-.5,.3),pl=(-.6,-1,.1)),'each'); o['hit']=s.hurt(g0,carry,on(LO,LA)); o['brace']=o['ready']
        return o
    def plain(s):
        """empty hands: peasants, townsfolk, whoever is not at war"""
        s.arm_with('plain')
        carry=lambda D,p:[s.held(D,p,'r',0),s.shield(D,p),s.held(D,p,'l',10),s.held(D,p,'r',0)]; o=s.common(carry); L=lambda n,F,secs:s.give(s.clip(n).loop(F=F),secs,True,carry,None,'clip','lr')
        o['ready']=L('idle-talking',48,3.6)
        ez,secs=s.wait(); o['ease']=s.give(ez,secs,True,carry,s.planted((.33,1.02,-.20),(.03,1,-.04),[.8,-.6,.5]))
        o['walk']=s.give(s.walk(),1.0,True,carry,lambda D,p:s.tote(D,p,'r',(.25,-.24,-.24),(.06,1,-.04),.5,1.,[.8,-.7,.2],give=.4)); o['run']=s.give(s.run(),.76,True,carry)
        # work in the field: up without haste, down with the weight of the back, then the clod is pulled up
        F=48; u=np.linspace(0,1,F); g0=s.still(s.clip('mining'),1,.0); g0=s.still(s.still(s.clip('two-handed-overhead-slam'),2).mix(s.still(s.clip('idle-a'),2),.4),1); hold=s.shaft(-.34); R0=(.16,-.22,-.40); A0=(.25,-.30,-.92); at=np.interp(u,[0,.10,.34,.42,.52,.62,.85,1],[0,.04,.19,.29,.40,.52,.82,1]); k=.8
        b=s.st.work(g0,F,3.4,pel=Lv.curve(F,[(0,(0,-.03,-.03)),(.32,(.03,.01,.05)),(.42,(-.01,-.06,-.12)),(.50,(-.02,-.10,-.16)),(.66,(.0,-.07,-.02)),(.85,(0,-.04,-.02)),(1,(0,-.03,-.03))]),bow=Lv.curve(F,[(0,22),(.32,-8),(.42,14),(.50,40),(.66,34),(.85,25),(1,22)]),trunk=Lv.curve(F,[(0,2),(.32,-16),(.50,12),(.70,4),(1,2)]),yaw=Lv.curve(F,[(0,0),(.32,-10),(.50,8),(1,0)]),heel=(None,Lv.curve(F,[(0,2),(.45,22),(.6,14),(.85,2),(1,2)])),look=.25)
        o['actA']=s.give(b,3.4,False,carry,s.way2(hold,[(0,R0),(.16,(.18,-.02,-.42)),(.32,(.16,.36,-.10)),(.41,(.12,.26,-.42)),(.48,(.06,-.10,-.56)),(.55,(.06,-.18,-.52)),(.70,(.14,-.24,-.26)),(.86,(.16,-.23,-.36)),(1,R0)],[(0,A0),(.16,(.28,.55,-.80)),(.32,(.25,.80,.55)),(.41,(.15,.75,-.65)),(.48,(.05,-.35,-.95)),(.55,(.05,-.52,-.86)),(.70,(.12,-.42,-.90)),(1,A0)],pr=(.8,-.5,.4),pl=(-.8,-.6,.2)),'each')
        fa=s.still(s.clip('idle-foldarms'),1); o['actB']=s.give(s.st.alive(fa,'139_02',.8,6.4,48,.8),6.6,True,carry,None,'clip','lr'); o['actC']=L('clapping',24,1.2)
        g1=s.still(s.clip('idle-a'),1); o['hit']=s.hurt(g1,carry); o['brace']=o['ready']; return o
    # -------- in the saddle: the legs round the barrel, the hips on the seat, the trunk at work
    SEAT=np.array([0,1.665,.03]); PACES=(('ease',52,-1,'sit',6.6),('walk',24,3,'walk',.7),('run',22,17,'run',.6),('panic',22,24,'run',.6))
    def seat(s):
        """how he sits: knees out and forward, shins hanging beside the girth, heels down"""
        m=s.still(s.clip('mount-idle'),2); m.root[:]=s.SEAT; m=m.mix(s.still(s.clip('idle-subtle'),2),1,UPPER+['pelvis'],False)
        for sd,b in((-1,'l'),(1,'r')):
            m=m.mix(s.still(s.clip('idle-subtle'),2),1,['thigh_'+b,'calf_'+b,'foot_'+b,'ball_'+b],False).turn('thigh_'+b,RT,34).turn('thigh_'+b,[0,0,1],sd*29).turn('calf_'+b,RT,-40).turn('foot_'+b,RT,6)
        return s.still(m,1)
    def saddle(s,F,lean=0.,how=None,secs=1.,**k):
        """in the saddle. how: 'sit', 'walk' (the trot), 'run' (the gallop): the horse moves under him, and he lets it: the
        loins give, the chest and the head stay almost still, knees and ankles are his springs (phases as in tools/beasts)"""
        t=np.arange(F)/F*2*np.pi; c=lambda n,ph:np.cos(n*(t-2*np.pi*ph)); z=0*t; b=s.seat()
        if how=='sit': b=b.turn('spine_01',RT,-lean).turn('neck_01',RT,lean*.6); m=s.st.alive(b,'139_02',.5,6.6,F,.55,legs=False); r=s.still(b,F); return r.mix(m,1,UPPER)
        if how=='walk': return s.st.work(b,F,secs,pel=np.stack([.010*c(1,.25),.013+.020*c(2,.21),-.008+.012*c(2,.05)],1),yaw=2.5*c(1,.1),roll=1.8*c(1,.25),bow=lean+3.*c(2,.16),trunk=-3.2*c(1,.12),side=-2.6*c(1,.27),nod=1.6*c(2,.26),look=.6,loop=True,lag=.05)
        if how=='run': return s.st.work(b,F,secs,pel=np.stack([z,.045+.034*c(1,.36),-.035+.028*c(1,.08)],1),pitch=5+4*c(1,.08),bow=lean+7.5*c(1,.09),trunk=2*c(1,.35),nod=-lean*.62-5.*c(1,.14),look=.35,loop=True,lag=.05)
        return s.still(b.turn('spine_01',RT,-lean).turn('neck_01',RT,lean*.6),F) if not k else s.st.work(b.turn('spine_01',RT,-lean).turn('neck_01',RT,lean*.6),F,secs,**k)
    def rein(s,D,p,w=1.,how=None):
        # the hand goes with the horse's mouth, not with the rider's hips
        F=len(D); t=np.arange(F)/F*2*np.pi; t=t if how=='run' else 2*t; g=np.stack([0*t,{'run':.012,'walk':.006}.get(how,0)*np.cos(t-1.),{'run':-.045,'walk':-.010}.get(how,0)*np.cos(t-.75)],1); s.reach(D,p,'l',s.SEAT+np.array([-.07,.26,-.33])+(p[:,0]-s.SEAT)*(.35 if how else 1.)+g,[.5,.6,-.5],pole=[-1.,-.45,.25],hold=2,w=w)
    def horseman(s,carry,rest,ease,walk,run,acts,left=True):
        """rest/ease/walk/run: (point, axis) of the right fist from the chest; acts: slot -> (tracks of the body, way, axes, secs)"""
        o={}; P=[.8,-.6,.5]
        def rh(at,ax,pole=P): return lambda D,p:(s.rein(D,p) if left else None,s.poise(D,p,'r',at,ax,pole,k=.8))
        def go(at,ax,how,k,secs): return lambda D,p:(s.rein(D,p,how=how) if left else None,s.tote(D,p,'r',at,ax,k,secs,P,give=.5,lag=.06))
        o['ready']=s.give(s.saddle(48,3,'sit'),4.8,True,carry,rh(*rest),None); o['ease']=s.give(s.saddle(52,-1,'sit'),6.6,True,carry,rh(*ease),None)
        o['walk']=s.give(s.saddle(24,3,'walk',.7),.7,True,carry,go(*walk,'walk',.6,.7),None); o['run']=s.give(s.saddle(22,17,'run',.6),.6,True,carry,go(*run,'run',.5,.6),None)
        o['brace']=o['ready']; o['panic']=s.give(s.saddle(22,24,'run',.6),.6,True,carry,go(*run,'run',.5,.6),None)
        F=40; w=np.arange(F)/F*2*np.pi; up=Lv.curve(F,[(0,0),(.12,-.5),(.27,1.),(.42,.2),(.6,-.6),(.77,1.25),(.92,.3)],loop=True); wide=s.kit=='lancer'
        def pump(D,p): s.rein(D,p); s.reach(D,p,'r',p[:,BI['spine_03']]+np.stack([(.50 if wide else .36)+0*w,(.20 if wide else .27)+(.08 if wide else .10)*Lv.late(up,.05,2./F,True),(-.24 if wide else -.11)+.02*up],1),np.stack([(-.22 if wide else -.32)+.08*np.sin(w-.5),(.95 if wide else .60)+0*w,(-.10 if wide else -.72)-.14*np.sin(2*w-.9)],1),pole=[1.,-.1,.3] if wide else [.9,.1,.4],hold=2)
        o['cheer']=s.give(s.saddle(F,-3,None,2.,pel=np.stack([0*w,.05+.045*up,-.02+0*w],1),bow=-6*np.maximum(up,0)+5*np.maximum(-up,0),trunk=8*np.sin(w-.5),side=4*np.sin(w-.8),nod=-5*np.maximum(up,0),look=.6,loop=True),2.,True,carry,pump,None)
        for k,(tr,way,ax,secs) in acts.items():
            F=36; tr={n:Lv.curve(F,v) for n,v in tr.items()}; m=s.saddle(F,3,None,secs,**tr)
            o[k]=s.give(m,secs,False,carry,lambda D,p,way=way,ax=ax:(s.rein(D,p),s.way(D,p,'r',[(0,rest[0])]+way+[(1,rest[0])],[(0,rest[1])]+ax+[(1,rest[1])],pole=[.9,-.3,.5],lag=.01)),None)
        F=18; sp=s.st.spring(F,.62,1.15,.42)*(1-ss(.72,1,np.linspace(0,1,F))); o['hit']=s.give(s.saddle(F,3,None,.62,pel=np.stack([.0*sp,0*sp,.03*sp],1),bow=-20*sp,trunk=-15*sp,side=8*sp,look=.45,nod=16*s.st.spring(F,.62,2.2,.35)-22*s.st.spring(F,.62,1.5,.34,.05)*(1-ss(.72,1,np.linspace(0,1,F)))),.62,False,carry,rh(*rest),None); o['down']=o['hit']
        for k,(ln,sd) in(('back',(-50,18)),('front',(62,-10)),('slump',(48,30))):
            # the arms go wide of the beast: the weapon falls along its side, never across it
            F=30; u=np.linspace(0,1,F); w=ss(0,.6,u); v=ss(0,.34,u)[:,None]; way=np.array(rest[0])*(1-v)+np.array([.62,-.20,-.14])*v; ax=np.array(rest[1],float)*(1-v)+np.array([.20,-.06,-1] if s.kit=='lancer' else [.42,-.66,-.62])*v
            def drop(D,p,way=way,ax=ax,v=v):
                g=p[:,0]+np.array([-.07,.26,-.33]); s.reach(D,p,'l',g*(1-v)+s.chest(p,-.60,-.20,-.10)*v,None,pole=[-1.,-.35,.25],hold=2); s.reach(D,p,'r',s.chest(p,*way.T),ax,pole=P,hold=2)
            m=s.saddle(F,3).turn('spine_01',RT,-ln*.55*w).turn('spine_02',[0,0,1],sd*w).turn('spine_03',RT,-ln*.35*w).turn('neck_01',RT,-ln*.4*w); o[k]=s.give(m,1.2,False,carry,drop,None)
        return o
    def lancer(s):
        s.arm_with('lancer')
        carry=lambda D,p:[s.held(D,p,'r',0),s.shield(D,p),s.held(D,p,'r',0),s.held(D,p,'r',0)]; R0=(.40,-.07,-.10); A0=(-.09,.02,-1)
        # behind the point there is the whole man, risen in the stirrups
        tr=dict(pel=[(0,(0,0,0)),(.15,(0,.0,.02)),(.31,(0,.055,-.05)),(.45,(0,.05,-.045)),(.75,(0,.01,0)),(1,(0,0,0))],trunk=[(0,0),(.15,-24),(.25,2),(.33,30),(.46,27),(.78,4),(1,0)],bow=[(0,0),(.15,-6),(.32,24),(.46,21),(.78,3),(1,0)],side=[(0,0),(.33,5),(.8,0),(1,0)])
        lowp=[(.08,(.41,-.07,.02)),(.16,(.42,-.05,.12)),(.24,(.38,-.01,-.18)),(.31,(.30,.03,-.48)),(.44,(.30,.02,-.45)),(.66,(.38,-.05,-.16))]; high=[(.08,(.38,.12,.04)),(.16,(.34,.29,.13)),(.24,(.30,.25,-.18)),(.31,(.22,.10,-.48)),(.44,(.22,.05,-.43)),(.66,(.36,-.04,-.16))]
        a1=[(.16,(-.07,-.02,-1)),(.31,(-.06,-.10,-1)),(.44,(-.06,-.09,-1)),(.70,(-.08,.0,-1))]; a2=[(.08,(-.06,-.10,-1)),(.16,(-.05,-.22,-1)),(.31,(-.05,-.44,-1)),(.44,(-.05,-.38,-1)),(.68,(-.08,-.05,-1))]
        return s.horseman(carry,(R0,A0),((.55,-.20,-.24),(-.04,1,-.04)),((.55,-.20,-.24),(-.04,1,-.02)),((.40,-.06,-.09),(-.09,.0,-1)),{'actA':(tr,lowp,a1,1.15),'actB':(tr,high,a2,1.2),'actC':(tr,lowp,a1,1.15)})
    def rider(s):
        s.arm_with('rider')
        carry=lambda D,p:[s.held(D,p,'r',18),s.shield(D,p),s.held(D,p,'r',18),s.held(D,p,'r',18)]; R0=(.31,-.12,-.22); A0=(.06,.95,-.25)
        # he rises in the stirrups with the arm, and comes down with the blow, leaning out over it
        cut=[(.08,(.36,.10,-.08)),(.17,(.36,.38,.10)),(.245,(.37,.28,-.18)),(.31,(.39,-.06,-.46)),(.38,(.37,-.32,-.28)),(.47,(.36,-.38,-.02)),(.60,(.40,-.30,.06)),(.78,(.37,-.18,-.12))]; axc=[(.08,(.10,1.,.10)),(.17,(.12,.45,.88)),(.245,(.20,.80,.50)),(.30,(.18,.35,-.95)),(.35,(.12,-.65,-.75)),(.42,(.08,-.96,.10)),(.50,(.10,-.70,.60)),(.62,(.30,-.10,.90)),(.78,(.25,.80,.25))]
        side=[(.08,(.16,.0,-.30)),(.17,(.0,.12,-.30)),(.25,(.12,.10,-.46)),(.31,(.36,.03,-.46)),(.38,(.54,.0,-.20)),(.48,(.55,-.02,.0)),(.68,(.44,-.08,-.12))]; axs=[(.08,(-.45,.85,.05)),(.17,(-.80,.50,.36)),(.25,(-.90,.32,-.35)),(.305,(-.20,.12,-1.)),(.355,(.60,.05,-.75)),(.41,(.95,.05,.05)),(.50,(.80,.20,.55)),(.68,(.45,.80,.15))]
        rise=[(0,(0,0,0)),(.16,(0,.065,.02)),(.33,(.025,.01,-.03)),(.48,(.025,.0,-.02)),(.78,(0,0,0)),(1,(0,0,0))]
        tr=dict(pel=rise,trunk=[(0,0),(.16,-26),(.26,0),(.35,28),(.48,24),(.8,3),(1,0)],bow=[(0,0),(.15,-9),(.34,24),(.48,20),(.8,3),(1,0)],side=[(0,0),(.16,-4),(.34,15),(.48,14),(.8,2),(1,0)]); tr2=dict(pel=rise,trunk=[(0,0),(.16,28),(.27,4),(.37,-30),(.5,-28),(.8,-4),(1,0)],bow=[(0,0),(.16,6),(.34,12),(.5,8),(.8,1),(1,0)],side=[(0,0),(.16,-4),(.36,12),(.5,10),(.8,1),(1,0)]); tr3=dict(pel=[(0,(0,0,0)),(.15,(0,0,.02)),(.31,(0,.05,-.05)),(.45,(0,.045,-.045)),(.78,(0,0,0)),(1,(0,0,0))],trunk=[(0,0),(.15,-20),(.33,30),(.46,27),(.78,4),(1,0)],bow=[(0,0),(.15,-5),(.32,24),(.46,21),(.78,3),(1,0)])
        thr=[(.08,(.34,-.08,-.04)),(.16,(.35,-.02,.13)),(.24,(.30,.0,-.20)),(.31,(.23,-.02,-.54)),(.44,(.24,-.04,-.50)),(.68,(.30,-.10,-.24))]; axt=[(.08,(-.02,.55,-.8)),(.16,(-.05,.05,-1)),(.31,(-.05,-.28,-1)),(.44,(-.05,-.24,-1)),(.68,(.02,.5,-.8))]
        return s.horseman(carry,(R0,A0),((.31,-.30,-.26),(.10,1,-.04)),((.31,-.28,-.26),(.10,1,-.02)),((.33,.08,-.12),(.04,.70,-.72)),{'actA':(tr,cut,axc,1.2),'actB':(tr2,side,axs,1.2),'actC':(tr3,thr,axt,1.15)})
    def horsebow(s):
        s.arm_with('horsebow')
        legs=lambda F,what:s.saddle(F,2); U=s.archer(legs,True); o={}
        for k,(m,secs,loop,carry,fix) in U.items(): m.root[:]=s.SEAT; o[k]=s.give(m,secs,loop,carry,fix,None,'lr')
        c=s.bowed(0,0); BL=(-.20,-.30,-.30); BA=(.10,.72,-.68); left=lambda D,p:s.reach(D,p,'l',s.chest(p,*BL),BA,pole=[-.8,-.7,.4],hold=2)
        for k,F,ln,how,secs in s.PACES: o[k]=s.give(s.saddle(F,ln,how,secs),secs,True,c,(lambda D,p:s.poise(D,p,'l',BL,BA,[-.8,-.7,.4])) if how=='sit' else (lambda D,p,secs=secs:s.tote(D,p,'l',BL,BA,.5,secs,[-.8,-.7,.4])),None)
        r=s.rider(); s.arm_with('horsebow')
        for k in('cheer','hit','down','back','front','slump','actB'): 
            o[k]=s.again(r['actA' if k=='actB' else k],c,left)
        o['brace']=o['ready']; return o
    def horsegun(s):
        s.arm_with('horsegun')
        legs=lambda F,what:s.saddle(F,2); U,stock,hold,PORT,AX0,pp,pl=s.shot(legs,.30); o={}
        for k,(m,secs,loop,carry,fix) in U.items(): m.root[:]=s.SEAT; o[k]=s.give(m,secs,loop,carry,fix,None)
        slope=lambda how,secs:(lambda D,p:(s.rein(D,p,how=how if how!='sit' else None),s.poise(D,p,'r',(.24,-.28,-.22),(.0,.95,-.31),[.8,-.8,.1]) if how=='sit' else s.tote(D,p,'r',(.24,-.28,-.22),(.0,.95,-.31),.4,secs,[.8,-.8,.1],give=.3)))
        for k,F,ln,how,secs in s.PACES: o[k]=s.give(s.saddle(F,ln,how,secs),secs,True,stock(),slope(how,secs),None)
        r=s.rider(); s.arm_with('horsegun')
        for k in('cheer','hit','down','back','front','slump','actB'):
            o[k]=s.again(r['actA' if k=='actB' else k],stock(),None)
        o['brace']=o['ready']; return o
