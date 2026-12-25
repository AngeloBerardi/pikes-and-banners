"""The movements of the men: free clips (Mesh2Motion, CC0) cut, mixed and fitted to each weapon.
make() gives {set: {slot: Clip(D, p, W, secs, loop)}}: 22 body bones and 4 carried things (weapon,
off hand, nock of the string, arrow), each a rotation and a point per frame."""
import numpy as np, body as B, rig as R, clear as C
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
    def __init__(s,rig): s.r=rig; s.g={m:rig.grip(m) for m in 'lr'}; s.cache={}; s.cl=C.Clear(rig); s.hang=None; s.horse=False; s.kit='sword'; s._far=None; s._sh=None; s._bl=None; s.told=[]; Mo.fk=staticmethod(s.fk)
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
        o=s.cl.run(D,p,loop,(pts,way) if way is not None else None,None if loose else s._far,s.kit in SHIELDED and not loose,s.horse,free,main=main,skirt=cloth,ground=not s.horse,lie=lie); s._sh=o.get('shield'); s._bl=o.get('blade') if lie is not None and main=='r' else None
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
    # -------- bodies shared by more than one weapon
    def walk(s,secs=.88,F=20): return s.clip('walk-relaxed').loop(F=F)
    def run(s,F=18): return s.clip('rifle-run').loop(F=F,phase=0)
    def lively(s,m,k=1.): return m
    def common(s,carry,left=None):
        """what everybody does alike, whatever he holds"""
        o={}
        rd=s.clip('idle-a').loop(F=2)
        def aloft(D,p):
            g=s.fist(D,p,'r')[0]; sw=np.sin(np.arange(len(D))/len(D)*4*np.pi); 
            if s.kit in('spear','pike','pole','throw','plain'): s.reach(D,p,'r',s.chest(p,.36,.30+.05*sw,-.26),np.stack([.02+.05*sw,1+0*sw,-.05+0*sw],1),hold=2,pole=[1.,-.1,.3])       # a shaft goes up beside him
            else: s.reach(D,p,'r',g+np.stack([0*sw+.03,.05*sw-.03,0*sw-.02],1),np.stack([.10+.10*sw,1+0*sw,-.14+0*sw],1),hold=2)
        o['cheer']=s.give(s.clip('cheer-one-arms').loop(F=36),1.7,True,carry,aloft)
        pn=s.clip('sprint').loop(F=16); ph=np.arange(16)/16*2*np.pi
        pn=pn.turn('head',UP,38+10*np.sin(ph)).turn('spine_01',RT,-8); o['panic']=s.give(pn,.66,True,carry)
        F=40
        o['back']=s.give(s.clip('death-d').warp([(0,.15),(.62,1.55),(1,2.17)],F),1.5,False,carry,ground=None,flat=True)
        o['front']=s.give(s.clip('death-a').warp([(0,.9),(.30,2.2),(.72,3.6),(1,4.6)],F),1.9,False,carry,ground=None,flat=True)
        o['slump']=s.give(s.clip('death-c').warp([(0,.12),(.55,1.27),(1,2.5)],F),1.5,False,carry,ground=None,flat=True)
        a=s.clip('hit-knockback').warp([(0,.0),(1,.6)],12); b=s.clip('laytoidle').warp([(0,.25),(1,1.53)],30)
        b=b.move([a.root[-1,0]*0,0,0]); w=ss(0,.35,np.linspace(0,1,30)); hold=Mo(np.repeat(a.q[-1:],30,0),np.repeat(a.root[-1:],30,0)); c=hold.mix(b,w); q=np.concatenate([a.q,c.q]); r=np.concatenate([a.root,c.root]); r[:,0]*=.3; r[:,2]*=.4
        dn=Mo(q,r); up=s.still(s.clip('idle-a'),dn.F); o['down']=s.give(dn.mix(up,.45*(1-ss(.05,.30,np.linspace(0,1,dn.F))),[b for b in UPPER]+LEGS),1.6,False,carry,ground=None,flat=True)
        def rest(D,p):
            # legs stretched a little, so that the skirts lie on them
            for m,x in(('l',-1),('r',1)): a=p[:,BI['foot_'+m]]+np.array([x*.03,0,-.17]); s.cl.bend(D,p,m,a,np.broadcast_to(np.array([x*.35,1.,0]),a.shape))
            s.cl.laid(D,p,True)
            # the hands on the knees
            for m,x in(('l',-1),('r',1)): h,k=p[:,BI['thigh_'+m]],p[:,BI['calf_'+m]]; s.reach(D,p,m,h*.18+k*.82+np.array([x*.02,.20,0]),None,pole=[x*1.,-.4,.3])
        o['spare']=s.give(s.clip('sit-ground-idle').loop(F=40).turn('spine_01',RT,-16).turn('head',RT,8),4.2,True,lambda D,p:s.beside(D,p,carry),rest,ground=None,flat=True,loose=True)
        return o
    # -------- one hand and a shield: swords, axes, maces, claws
    def sword(s):
        s.arm_with('sword')
        carry=lambda tilt=18.: (lambda D,p:[s.held(D,p,'r',tilt),s.shield(D,p),s.held(D,p,'r',tilt),s.held(D,p,'r',tilt)])
        o=s.common(carry())
        F=40; gd=s.clip('idle-shield').loop(F=F); w=np.arange(F)/F*2*np.pi
        def guard(D,p):
            at=p[:,BI['spine_03']]+np.stack([.30+.012*np.sin(w[:len(D)]),-.24+.014*np.cos(w[:len(D)]),-.30+0*w[:len(D)]],1); s.reach(D,p,'r',at,[-.18,.80,-.56],pole=[.7,-.8,.25])
        o['ready']=s.give(gd,2.6,True,carry(),guard)
        ez=s.clip('one-hand-weapon-idle').loop(F=F); o['ease']=s.give(ez,3.0,True,carry(25))
        wk=s.walk(); 
        def shoulder(D,p):
            sw=np.sin(np.arange(len(D))/len(D)*2*np.pi); at=p[:,BI['spine_03']]+np.stack([.27+0*sw,-.27+.012*sw,-.25-.04*sw],1); s.reach(D,p,'r',at,[.12,1,-.04],pole=[.8,-.7,.4],hold=2)
        wk=wk.mix(gd,.75,[b for b in ARMS if b.endswith('_l')]); o['walk']=s.give(wk,.88,True,carry(),shoulder)
        rn=s.run().mix(gd,.85,[b for b in ARMS if b.endswith('_l')])
        def aloft(D,p):
            sw=np.sin(np.arange(len(D))/len(D)*2*np.pi); at=p[:,BI['spine_03']]+np.stack([.30+0*sw,-.20+.02*np.abs(sw),-.22-.07*sw],1); s.reach(D,p,'r',at,[.16,.86,.48],pole=[.8,-.8,.4],hold=2)
        o['run']=s.give(rn,.70,True,carry(),aloft)
        L=[b for b in ARMS if b.endswith('_l')]; F=30; u=np.linspace(0,1,F); g1=Mo(np.repeat(gd.q[:1],F,0),np.repeat(gd.root[:1],F,0)); keep=1-ss(.0,.16,u)*(1-ss(.62,1.,u))
        a=s.clip('one-hand-slash-combo').warp([(0,.10),(.18,.22),(.32,.46),(.55,.80),(1,1.45)],F); a=a.mix(g1,.7,L).mix(g1,.35,LEGS); opn=ss(.12,.32,u)*(1-ss(.62,.95,u))
        def wide(k,v):
            def f(D,p): s.reach(D,p,'r',p[:,BI['spine_03']]+[.30,-.24,-.30],[-.18,.80,-.56],w=keep,pole=[.7,-.8,.25]); g=s.fist(D,p,'l')[0]; s.reach(D,p,'l',g+np.asarray(v)*k[:,None],None,pole=[-.9,-.5,.1])
            return f
        o['actA']=s.give(a.mix(g1,keep),1.15,False,carry(),wide(opn,[-.24,.06,.02]),'each')
        a=s.clip('sword-attack').warp([(0,.0),(.20,.38),(.33,.70),(.60,1.05),(1,1.6)],F); a=a.mix(g1,.80,L).mix(g1,.40,LEGS+['pelvis'],True); o['actB']=s.give(a.mix(g1,keep),1.2,False,carry(),wide(opn,[-.18,.04,-.06]),'each')
        a=s.clip('dagger-stab').warp([(0,.0),(.16,.12),(.30,.36),(.6,.62),(1,1.2)],F).mix(g1,.8,L); o['actC']=s.give(a.mix(g1,keep),1.1,False,carry(35),lambda D,p:s.reach(D,p,'r',p[:,BI['spine_03']]+[.30,-.24,-.30],[-.18,.80,-.56],w=keep,pole=[.7,-.8,.25]),'each')
        o['hit']=s.hurt(gd,carry(),guard)
        o['brace']=s.give(gd.mix(s.clip('defend').loop(F=40),.42,None,True).turn('spine_01',RT,-6),2.2,True,carry(),guard)
        return o
    def hurt(s,base,carry,fix=None,F=14):
        u=np.linspace(0,1,F); w=ss(0,.18,u)*(1-ss(.45,1,u)); b=Mo(np.repeat(base.q[:1],F,0),np.repeat(base.root[:1],F,0))
        b=b.turn('spine_01',RT,26*w).turn('spine_03',UP,18*w).turn('neck_01',RT,18*w).turn('head',RT,12*w).turn('calf_r',RT,-22*w).turn('thigh_l',RT,14*w).move([0,0,0]); b.root[:,2]+=.10*w; b.root[:,1]-=.03*w
        return s.give(b,.55,False,carry,fix,'each')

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
        o=s.common(carry); F=40; P=[.7,-.7,.5]; gd=s.clip('idle-shield').loop(F=F); sn,cs=s.beat(F)
        AX=np.array([-.03,.05,-1.])
        lev=lambda D,p:s.reach(D,p,'r',s.chest(p,.27,-.27+.012*s.beat(len(D))[0],.05),AX,pole=P,hold=2)
        o['ready']=s.give(gd,2.6,True,carry,lev)
        def stood(D,p): s.reach(D,p,'r',np.array([.36,.99,-.20])+[p[0,0,0],0,p[0,0,2]],[.03,1,-.02],pole=[.8,-.6,.5],hold=2)
        o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.1,True,carry,stood)
        wk=s.walk().mix(gd,.6,[b for b in ARMS if b.endswith('_l')])
        o['walk']=s.give(wk,.88,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.27,-.26,-.20-.03*s.beat(len(D))[0]),[.05,1,.10],pole=[.8,-.6,.5],hold=2))
        rn=s.run().mix(gd,.85,[b for b in ARMS if b.endswith('_l')])
        o['run']=s.give(rn,.70,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.29,-.28,.06-.06*s.beat(len(D))[0]),[-.02,.16,-1],pole=P,hold=2))
        F=30; u=np.linspace(0,1,F); L=[b for b in ARMS if b.endswith('_l')]; g1=s.still(gd,F); th=ss(.02,.17,u)*(1-ss(.18,.31,u)); hi=ss(.17,.31,u)*(1-ss(.50,.95,u))
        b=g1.turn('spine_01',UP,-16*th+30*hi).turn('spine_03',UP,-12*th+16*hi).turn('spine_01',RT,6*th-14*hi).turn('thigh_l',RT,14*hi).turn('calf_l',RT,-26*hi).turn('thigh_r',RT,-14*hi).turn('head',UP,18*th-30*hi); b.root[:,2]+=.05*th-.16*hi; b.root[:,1]-=.05*hi
        way=s.keys(F,[(0,(.27,-.27,.05)),(.17,(.32,-.22,.24)),(.31,(.17,-.02,-.50)),(.42,(.17,-.04,-.46)),(1,(.27,-.27,.05))])
        o['actA']=s.give(b,1.1,False,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,*way.T),[-.03,.07,-1],pole=P,hold=2),'each')
        way2=s.keys(F,[(0,(.27,-.27,.05)),(.17,(.33,.26,.12)),(.31,(.14,.16,-.50)),(.42,(.15,.12,-.46)),(1,(.27,-.27,.05))]); ax=s.keys(F,[(0,(-.03,.05,-1)),(.17,(-.05,-.12,-1)),(.31,(-.05,-.34,-1)),(.45,(-.05,-.25,-1)),(1,(-.03,.05,-1))])
        o['actB']=s.give(b,1.15,False,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,*way2.T),ax,pole=[.9,-.2,.6],hold=2),'each')
        o['actC']=o['actA']; o['hit']=s.hurt(gd,carry,lev)
        o['brace']=s.give(gd.mix(s.clip('defend').loop(F=40),.42,None,True).turn('spine_01',RT,-6),2.2,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.27,-.25,.06),[-.03,.17,-1],pole=P,hold=2))
        return o
    # -------- both hands on a long shaft
    def shaft(s,far):
        """the weapon lies in the right fist along its thumb; the left one closes on it `far` metres on"""
        def fix(D,p,at,ax,far=far,pr=(.7,-.6,.5),pl=(-.7,-.7,.1),w=1.,wl=1.):
            s.reach(D,p,'r',at,ax,pole=np.array(pr),hold=2,w=w); s._far=far; g,a,_,_=s.fist(D,p,'r'); s.reach(D,p,'l',g+a*far,a,pole=np.array(pl),hold=2 if far>0 else 2,w=wl)
        return fix
    def pike(s):
        s.arm_with('pike')
        carry=lambda D,p:[s.held(D,p,'r',0)]*4; o=s.common(carry); hold=s.shaft(.44); F=40; base=s.clip('spear-thrust').loop(F=2); gd=s.still(base,F).mix(s.clip('idle-a').loop(F=F),.25)
        AX=np.array([-.13,.035,-1.]); at=lambda p,dy=0.,dz=0.:s.chest(p,.29,-.19+dy,.07+dz)
        o['ready']=s.give(gd,2.6,True,carry,lambda D,p:hold(D,p,at(p,.010*s.beat(len(D))[0]),AX))
        o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.2,True,carry,lambda D,p:s.reach(D,p,'r',np.array([.33,1.18,-.22])+[p[0,0,0],0,p[0,0,2]],[.01,1,-.01],pole=[.8,-.6,.4],hold=2))
        o['walk']=s.give(s.walk(),.88,True,carry,lambda D,p:hold(D,p,s.chest(p,.15,-.02,-.22),[-.05,1,.09],far=-.36,pr=(.9,-.5,.2),pl=(-.8,-.6,-.1)))
        o['run']=s.give(s.clip('polearm-run').loop(F=18),.70,True,carry,lambda D,p:hold(D,p,s.chest(p,.26,-.30,-.06),[-.14,.66,-.72],far=.42))
        F=30; u=np.linspace(0,1,F); a=s.clip('spear-thrust').warp([(0,.0),(.16,.27),(.31,.53),(.45,.60),(1,1.33)],F); th=ss(.02,.17,u)*(1-ss(.18,.31,u)); hi=ss(.17,.31,u)*(1-ss(.50,.95,u))
        way=s.keys(F,[(0,(.29,-.19,.07)),(.17,(.32,-.16,.24)),(.31,(.24,-.06,-.28)),(.44,(.24,-.07,-.24)),(1,(.29,-.19,.07))])
        o['actA']=s.give(a.mix(s.still(gd,F),1-ss(0,.15,u)*(1-ss(.8,1,u))),1.15,False,carry,lambda D,p:hold(D,p,s.chest(p,*way.T),AX),'each')
        way2=way+np.stack([0*u,.16*hi+.10*th,0*u],1); ax2=np.stack([-.13+0*u,.035-.16*hi+0*u,-1+0*u],1)
        o['actB']=s.give(a.mix(s.still(gd,F),1-ss(0,.15,u)*(1-ss(.8,1,u))),1.2,False,carry,lambda D,p:hold(D,p,s.chest(p,*way2.T),ax2),'each'); o['actC']=o['actA']
        o['hit']=s.hurt(gd,carry,lambda D,p:hold(D,p,at(p),AX))
        low=s.still(s.clip('two-hand-blast'),40,.5).mix(s.clip('idle-a').loop(F=40),.12).turn('spine_01',RT,9).turn('neck_01',RT,8)          # low, but with his face to the enemy
        o['brace']=s.give(low,2.2,True,carry,lambda D,p:hold(D,p,s.chest(p,.33,-.38,.04+.006*s.beat(len(D))[0]),[-.13,.17,-1]))
        return o
    def swung(s,far,tall,rest,R0,A0,low):
        """R0, A0: where the right fist is on guard, from the chest, and the way of the shaft; low: the same when he stands fast"""
        carry=lambda D,p:[s.held(D,p,'r',0)]*4; o=s.common(carry); hold=s.shaft(far); F=40; gd=s.still(s.clip('two-handed-overhead-slam'),F).mix(s.clip('idle-a').loop(F=F),.18)
        def keep(D,p,wl=1.):
            s._far=far; g,a,_,_=s.fist(D,p,'r'); s.reach(D,p,'l',g+a*far,a,pole=np.array([-.7,-.7,.1]),hold=2,w=wl)
        o['ready']=s.give(gd,2.6,True,carry,lambda D,p:hold(D,p,s.chest(p,R0[0],R0[1]+.01*s.beat(len(D))[0],R0[2]),A0))
        if rest=='ground': o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.2,True,carry,lambda D,p:s.reach(D,p,'r',np.array([.35,tall,-.21])+[p[0,0,0],0,p[0,0,2]],[.02,1,-.02],pole=[.8,-.6,.4],hold=2))
        else: o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.2,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.24,-.24,-.26),[.07,1,-.05],pole=[.8,-.7,.2],hold=2))
        o['walk']=s.give(s.walk(),.88,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.23,-.20,-.27),[.04,1,-.04],pole=[.8,-.7,.2],hold=2) if rest=='ground' else hold(D,p,s.chest(p,.12,-.20,-.34+.01*s.beat(len(D))[0]),[.42,.86,-.26]))
        o['run']=s.give(s.clip('rifle-run').loop(F=18),.70,True,carry,lambda D,p:hold(D,p,s.chest(p,.17,-.10,-.33+.015*s.beat(len(D))[0]),[.52,.80,-.28]))
        F=32; u=np.linspace(0,1,F); g1=s.still(gd,F); kp=1-ss(0,.14,u)*(1-ss(.72,1,u)); at=lambda p:s.chest(p,*R0)
        def swing(D,p):
            # out of the guard and back into it
            g,a,_,_=s.fist(D,p,'r'); k=kp[:,None]; ax=np.array([nrm(v) for v in a*(1-k)+nrm(np.array(A0))*k]); s.reach(D,p,'r',g*(1-k)+at(p)*k,ax,pole=[.7,-.6,.5],hold=2); keep(D,p)
        for nm,cl,mk in(('actA','two-handed-overhead-slam',[(0,0),(.20,.42),(.32,.80),(.5,1.02),(1,1.79)]),('actB','two-handed-horizontal-swing',[(0,0),(.20,.36),(.32,.66),(.55,.98),(1,1.62)])):
            a=s.clip(cl).warp(mk,F).mix(g1,.25,LEGS).mix(g1,kp); o[nm]=s.give(a,1.3,False,carry,swing,'each')
        a=s.clip('spear-thrust').warp([(0,.0),(.16,.27),(.31,.53),(.45,.60),(1,1.33)],F); way=s.keys(F,[(0,R0),(.17,(.24,-.17,-.34)),(.33,(.24,-.04,-.58)),(.46,(.24,-.05,-.54)),(1,R0)]); ax=s.keys(F,[(0,A0),(.17,(.12,.40,-.88)),(.33,(-.12,.12,-1)),(.50,(-.10,.14,-1)),(1,A0)])
        o['actC']=s.give(a.mix(g1,1-ss(0,.15,u)*(1-ss(.8,1,u))),1.2,False,carry,lambda D,p:hold(D,p,s.chest(p,*way.T),ax),'each')
        o['hit']=s.hurt(gd,carry,lambda D,p:hold(D,p,at(p),A0))
        o['brace']=s.give(gd.mix(s.still(s.clip('two-hand-blast'),40,.5),.4),2.2,True,carry,lambda D,p:hold(D,p,s.chest(p,*low[0]),low[1]))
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
        o={}; F=40; pull=s.clip('bow-pull'); full=s.clip('bow-pull-hold'); rel=s.clip('bow-release'); sn,cs=s.beat(F); U=[b for b in UPPER]
        nocked=lambda D,p:None
        rd=legs(F).mix(s.still(pull,F,.27),1,U).turn('spine_01',UP,12)
        o['ready']=(rd,2.8,True,s.bowed(.12,1.),nocked)
        F=20; u=np.linspace(0,1,F); w=legs(F).mix(pull.warp([(0,.27*2.5),(.72,1.30),(1,1.5)],F),1,U).turn('spine_01',UP,12-30.6*ss(.05,.55,u)); o['actC']=(w,1.1,False,s.bowed(.12+.88*ss(.05,.55,u),1.),None)
        F=48; u=np.linspace(0,1,F); a=s.still(full,F).mix(rel.warp([(0,0),(.07,.22),(.16,.6),(1,1.)],F),ss(0,.05,u)); b=s.still(pull,F,.27); w=ss(.14,.30,u); m=legs(F).mix(a.mix(b,w),1,U).turn('spine_01',UP,-18.6+30.6*w)
        way=s.keys(F,[(0,(0,0,0)),(.14,(0,0,0)),(.30,(.20,.20,.06)),(.38,(.19,.22,.10)),(.46,(.22,.34,-.04)),(.60,(.10,.06,-.36)),(.68,(.02,.02,-.42)),(1,(0,0,0))]); k=ss(.12,.26,u)*(1-ss(.68,.80,u))
        def fetch(D,p):
            at=p[:,BI['spine_03']]+np.einsum('fij,fj->fi',D[:,BI['spine_03']],way); s.reach(D,p,'r',at,None,w=k,pole=np.array([.9,.1,.5]))
        seen=np.where(u<.34,0,np.where(u<.40,.12*ss(.34,.40,u)*4,.5))*1.0; seen=np.where(u>.58,.5+.5*ss(.58,.70,u),seen); seen=np.where((u>=.40)&(u<=.58),.45,seen)
        o['actA']=(m,2.4,False,s.bowed(np.where(u<.01,1.,0)+.12*ss(.72,.9,u),seen),fetch)
        return o
    def bow(s):
        s.arm_with('bow')
        idle=s.clip('idle-a'); legs=lambda F:s.still(s.clip('bow-pull-hold'),F).mix(idle.loop(F=F),.25,LEGS)
        o=s.common(s.bowed(0,0)); U=s.archer(legs)
        for k,(m,secs,loop,carry,fix) in U.items(): o[k]=s.give(m,secs,loop,carry,fix,'each','lr')
        F=40; o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.1,True,s.bowed(0,0),lambda D,p:s.reach(D,p,'l',np.array([-.30,.98,-.20])+[p[0,0,0],0,p[0,0,2]],[.05,1,-.12],pole=[-.8,-.6,.4],hold=2))
        car=lambda y,z,ax:(lambda D,p:s.reach(D,p,'l',s.chest(p,-.27,y,z-.03*s.beat(len(D))[0]),ax,pole=[-.8,-.7,.4],hold=2))
        o['walk']=s.give(s.walk(),.88,True,s.bowed(0,0),car(-.36,-.12,[.05,.80,-.60])); o['run']=s.give(s.run().mix(s.clip('jog').loop(F=18),.5,[b for b in ARMS if b.endswith('_r')]),.70,True,s.bowed(0,0),car(-.30,-.14,[.05,.62,-.78]))
        F=30; u=np.linspace(0,1,F); g1=s.still(legs(F).mix(s.still(s.clip('bow-pull'),F,.27),1,UPPER),F); o['actB']=s.give(s.clip('kick-front').warp([(0,0),(.30,s.clip('kick-front').dur*.42),(1,s.clip('kick-front').dur)],F).mix(g1,1-ss(0,.12,u)*(1-ss(.8,1,u))).mix(g1,.6,ARMS),1.1,False,s.bowed(0,0),None,'each')
        o['cheer']=s.give(s.clip('cheer-two-arms').loop(F=30),1.4,True,s.bowed(0,0)); o['hit']=s.hurt(g1,s.bowed(.0,0)); o['brace']=o['ready']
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
        F=40; aim=s.clip('rifle-fire'); port=s.clip('rifle-idle'); U=UPPER; pp=(.9,-.35,.3); pl=(-.4,-1,.1)
        AIM=(.10,.055,-.20); PORT=(.17,-.20,-.17); AX0=[-.30,.30,-.90]; AX1=[-.03,.02,-1]
        o['ready']=(legs(F).mix(port.loop(F=F),1,U),2.7,True,stock(),lambda D,p:hold(D,p,s.chest(p,PORT[0],PORT[1]+.01*s.beat(len(D))[0],PORT[2]),AX0,pr=pp,pl=pl))
        F=20; u=np.linspace(0,1,F); k=ss(.05,.6,u); m=legs(F).mix(s.still(port,F).mix(s.still(aim,F),k),1,U); w=s.keys(F,[(0,PORT),(.05,PORT),(.6,AIM),(1,AIM)]); ax=s.keys(F,[(0,AX0),(.05,AX0),(.6,AX1),(1,AX1)])
        o['actC']=(m,1.0,False,stock(),lambda D,p,w=w,ax=ax:hold(D,p,s.chest(p,*w.T),ax,pr=pp,pl=pl))
        F=48; u=np.linspace(0,1,F); L=(.12,-.36,-.26); AL=[-.12,.55,-.82]; kick=ss(0,.03,u)*(1-ss(.03,.14,u))
        w=s.keys(F,[(0,AIM),(.12,AIM),(.30,L),(.74,L),(1,PORT)]); w[:,2]+=.09*kick; w[:,1]+=.02*kick; ax=s.keys(F,[(0,AX1),(.12,AX1),(.30,AL),(.74,AL),(1,AX0)]); ax[:,1]+=.16*kick
        m=legs(F).mix(s.still(aim,F).mix(s.clip('rifle-reload').warp([(0,0),(.2,.2),(.8,2.2),(1,2.7)],F),ss(.12,.3,u)),1,U).turn('spine_01',RT,-7*ss(.15,.35,u)*(1-ss(.7,.9,u)))
        off=ss(.26,.36,u)*(1-ss(.70,.82,u)); pullk=ss(.36,.42,u)*(1-ss(.60,.66,u)); hand=s.keys(F,[(0,(0,.34,0)),(.32,(0,.34,0)),(.42,(.0,.47,.04)),(.56,(0,.16,.06)),(.62,(.0,.16,.06)),(.72,(0,.38,.05)),(.82,(0,.34,0)),(1,(0,.34,0))])
        def load(D,p,w=w,ax=ax):
            s.reach(D,p,'r',s.chest(p,*w.T),ax,pole=np.array(pp),hold=2); g,a,_,_=s.fist(D,p,'r'); up=np.stack([basis(a[f],[0,-1,0])[:,2] for f in range(len(D))]); s.reach(D,p,'l',g+a*hand[:,1:2]*(far/.34)+up*hand[:,2:3],a,pole=np.array(pl),hold=2,w=1)
        ck=np.where(u<.01,1.,1-ss(0,.035,u)); ck=np.maximum(ck,ss(.44,.57,u)); o['actA']=(m,2.6,False,stock(ck),load)
        return o,stock,hold,PORT,AX0,pp,pl
    def gun(s):
        s.arm_with('gun')
        idle=s.clip('idle-a'); legs=lambda F:s.still(s.clip('rifle-idle'),F).mix(idle.loop(F=F),.25,LEGS)
        U,stock,hold,PORT,AX0,pp,pl=s.shot(legs); o=s.common(stock())
        for k,(m,secs,loop,carry,fix) in U.items(): o[k]=s.give(m,secs,loop,carry,fix,'each')
        F=40; slope=lambda x=.27,y=-.29,z=-.27:(lambda D,p:s.reach(D,p,'r',s.chest(p,x,y,z),[.0,.95,-.31],pole=[.8,-.8,.1],hold=2))
        o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.1,True,stock(),slope()); o['walk']=s.give(s.walk(),.88,True,stock(),slope())
        o['run']=s.give(s.clip('rifle-run').loop(F=18),.70,True,stock(),lambda D,p:hold(D,p,s.chest(p,.17,-.24,-.17),[-.55,.62,-.60],pr=pp,pl=pl))
        F=30; u=np.linspace(0,1,F); g1=s.still(legs(F).mix(s.still(s.clip('rifle-idle'),F),1,UPPER),F); w=s.keys(F,[(0,PORT),(.16,(.24,-.05,.02)),(.30,(.02,.06,-.46)),(.45,(.04,.04,-.42)),(1,PORT)]); ax=s.keys(F,[(0,AX0),(.16,(-.25,.85,-.45)),(.30,(-.85,.5,.12)),(.45,(-.8,.55,.0)),(1,AX0)])
        o['actB']=s.give(s.clip('spear-thrust').warp([(0,.0),(.16,.27),(.31,.53),(.45,.60),(1,1.33)],F).mix(g1,1-ss(0,.12,u)*(1-ss(.8,1,u))),1.15,False,stock(),lambda D,p:hold(D,p,s.chest(p,*w.T),ax,pr=pp,pl=pl),'each')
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
        o=s.common(carry()); F=40; tc=s.clip('spear-throw'); U=UPPER; gd=s.clip('idle-a').loop(F=F).mix(s.clip('idle-shield').loop(F=F),.7,[b for b in ARMS if b.endswith('_l')]); H=[-.06,.10,-1.]; P=[.9,-.3,.5]
        up=lambda D,p:s.reach(D,p,'r',s.chest(p,.29,.10+.012*s.beat(len(D))[0],.06),H,pole=P,hold=2)
        o['ready']=s.give(gd,2.7,True,carry(),up)
        o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.1,True,carry(),lambda D,p:s.reach(D,p,'r',np.array([.34,1.02,-.20])+[p[0,0,0],0,p[0,0,2]],[.03,1,-.03],pole=[.8,-.6,.5],hold=2))
        o['walk']=s.give(s.walk(),.88,True,carry(),lambda D,p:s.reach(D,p,'r',s.chest(p,.27,-.24,-.24-.03*s.beat(len(D))[0]),[.05,1,-.06],pole=[.8,-.7,.3],hold=2))
        o['run']=s.give(s.run().mix(s.clip('jog').loop(F=18),.6,[b for b in ARMS if b.endswith('_l')]),.70,True,carry(),lambda D,p:s.reach(D,p,'r',s.chest(p,.31,.10,.04-.04*s.beat(len(D))[0]),[-.04,.22,-1],pole=P,hold=2))
        F=18; u=np.linspace(0,1,F); g1=s.still(gd,F); cock=tc.warp([(0,.0),(.7,.36),(1,.38)],F).mix(g1,1-ss(0,.4,u)); w=s.keys(F,[(0,(.29,.10,.06)),(.7,(.40,.14,.34)),(1,(.41,.14,.36))])
        o['actC']=s.give(cock,.95,False,carry(),lambda D,p:s.reach(D,p,'r',s.chest(p,*w.T),[-.10,.20,-1],pole=[.9,-.2,.6],hold=2),'each')
        F=44; u=np.linspace(0,1,F); g1=s.still(gd,F); fly=tc.warp([(0,.38),(.10,.62),(.20,.80),(.45,1.1),(1,1.33)],F).mix(g1,ss(.40,.66,u)); w2=s.keys(F,[(0,(.41,.14,.36)),(.09,(.18,.26,-.46)),(.18,(.02,-.20,-.50)),(.40,(-.10,-.16,-.34)),(.50,(-.10,-.14,-.34)),(.72,(.27,-.05,-.12)),(1,(.29,.10,.06))]); ax2=s.keys(F,[(0,(-.10,.20,-1)),(.09,(-.05,-.05,-1)),(.18,(-.1,-.5,-.8)),(.40,(.1,.9,-.3)),(.52,(.1,.9,-.3)),(.76,(-.06,.12,-1)),(1,H)])
        gone=ss(.075,.10,u)*(1-ss(.46,.52,u)); o['actA']=s.give(fly,2.2,False,carry(gone),lambda D,p:s.reach(D,p,'r',s.chest(p,*w2.T),ax2,pole=[.9,-.3,.4],hold=2),'each')
        sp=s.spear_strike(gd); o['actB']=s.give(sp[0],1.1,False,carry(),sp[1],'each')
        o['hit']=s.hurt(gd,carry(),up); o['brace']=o['ready']
        return o
    def spear_strike(s,gd):
        F=30; u=np.linspace(0,1,F); g1=s.still(gd,F); th=ss(.02,.17,u)*(1-ss(.18,.31,u)); hi=ss(.17,.31,u)*(1-ss(.50,.95,u))
        b=g1.turn('spine_01',UP,-16*th+30*hi).turn('spine_03',UP,-12*th+16*hi).turn('spine_01',RT,6*th-14*hi).turn('thigh_l',RT,14*hi).turn('calf_l',RT,-26*hi).turn('thigh_r',RT,-14*hi).turn('head',UP,18*th-30*hi); b.root[:,2]+=.05*th-.16*hi
        way=s.keys(F,[(0,(.29,.10,.06)),(.17,(.33,.22,.16)),(.31,(.14,.12,-.50)),(.42,(.15,.08,-.46)),(1,(.29,.10,.06))]); ax=s.keys(F,[(0,(-.06,.10,-1)),(.17,(-.05,-.12,-1)),(.31,(-.05,-.30,-1)),(.45,(-.05,-.25,-1)),(1,(-.06,.10,-1))])
        return b,lambda D,p:s.reach(D,p,'r',s.chest(p,*way.T),ax,pole=[.9,-.2,.6],hold=2)
    def pipe(s):
        s.arm_with('pipe')
        carry=lambda D,p:[s.held(D,p,'r',0)]*4; o=s.common(carry); hold=s.shaft(.26); F=40; idle=s.clip('idle-a'); gd=s.still(s.clip('rifle-idle'),F).mix(idle.loop(F=F),.4); LO=(.14,-.16,-.22); LA=[-.30,.45,-.85]
        def mouth(p,x=.035,y=.045,z=-.135): return p[:,BI['head']]+[x,y,z]
        o['ready']=s.give(gd,2.7,True,carry,lambda D,p:hold(D,p,s.chest(p,*LO),LA,pr=(.9,-.5,.3),pl=(-.6,-1,.1)))
        o['ease']=s.give(s.clip('idle-subtle').loop(F=F),3.1,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.26,-.32,-.16),[.03,1,-.10],pole=[.8,-.6,.5],hold=2))
        o['walk']=s.give(s.walk(),.88,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.26,-.26,-.24),[.05,1,-.06],pole=[.8,-.7,.3],hold=2)); o['run']=s.give(s.clip('rifle-run').loop(F=18),.70,True,carry,lambda D,p:hold(D,p,s.chest(p,.17,-.24,-.17),[-.55,.62,-.60],pr=(.9,-.5,.3),pl=(-.6,-1,.1)))
        def to(F,k,extra=0.):
            def fix(D,p):
                a=s.chest(p,*LO); b=mouth(p); at=a*(1-k[:,None])+b*k[:,None]; ax=np.array(LA)*(1-k[:,None])+np.array([-.02,.10,-1])*k[:,None]; hold(D,p,at,ax,pr=(.9,-.5,.3),pl=(-.6,-1,.1))
            return fix
        F=20; u=np.linspace(0,1,F); o['actC']=s.give(s.still(gd,F),1.0,False,carry,to(F,ss(.05,.6,u)))
        F=40; u=np.linspace(0,1,F); puff=ss(0,.03,u)*(1-ss(.05,.14,u)); o['actA']=s.give(s.still(gd,F).turn('spine_02',RT,-7*puff).turn('head',RT,-6*puff),2.2,False,carry,to(F,1-ss(.18,.45,u)))
        sp=s.spear_strike(gd); o['actB']=s.give(s.clip('dagger-stab').warp([(0,.0),(.16,.12),(.30,.36),(.6,.62),(1,1.2)],30).mix(s.still(gd,30),1-ss(0,.12,np.linspace(0,1,30))*(1-ss(.8,1,np.linspace(0,1,30)))),1.1,False,carry,None,'each'); o['hit']=s.hurt(gd,carry,lambda D,p:hold(D,p,s.chest(p,*LO),LA,pr=(.9,-.5,.3),pl=(-.6,-1,.1))); o['brace']=o['ready']
        return o
    def plain(s):
        """empty hands: peasants, townsfolk, whoever is not at war"""
        s.arm_with('plain')
        carry=lambda D,p:[s.held(D,p,'r',0),s.shield(D,p),s.held(D,p,'l',10),s.held(D,p,'r',0)]; o=s.common(carry); L=lambda n,F,secs:s.give(s.clip(n).loop(F=F),secs,True,carry,None,'clip','lr')
        o['ready']=L('idle-talking',40,3.6)
        o['ease']=s.give(s.clip('idle-subtle').loop(F=40),3.2,True,carry,lambda D,p:s.reach(D,p,'r',np.array([.33,1.02,-.20])+[p[0,0,0],0,p[0,0,2]],[.03,1,-.04],pole=[.8,-.6,.5],hold=2))
        o['walk']=s.give(s.clip('walk-relaxed').loop(F=24),1.05,True,carry,lambda D,p:s.reach(D,p,'r',s.chest(p,.25,-.22,-.26),[.06,1,-.04],pole=[.8,-.7,.2],hold=2)); o['run']=s.give(s.clip('jog').loop(F=20),.80,True,carry)
        def two(D,p): s._far=-.30; g,a,_,_=s.fist(D,p,'r'); s.reach(D,p,'l',g-a*.30,a,pole=np.array([-.7,-.7,.1]),hold=2)
        m=s.clip('mining'); o['actA']=s.give(m.warp([(0,m.dur),(.30,.37),(.50,.73),(.75,1.0),(1,m.dur)],36),3.4,False,carry,two,'each')
        o['actB']=L('idle-foldarms',40,3.0); o['actC']=L('clapping',24,1.2)
        o['hit']=s.hurt(s.clip('idle-a'),carry); o['brace']=o['ready']; o['cheer']=s.give(s.clip('cheer-two-arms').loop(F=30),1.4,True,carry); return o
    # -------- in the saddle: the legs round the barrel, the hips on the seat, the trunk at work
    SEAT=np.array([0,1.665,.03])
    def saddle(s,F,lean=0.,sway=0.):
        m=s.still(s.clip('mount-idle'),F); m.root[:]=s.SEAT; sn,cs=s.beat(F); m=m.mix(s.still(s.clip('idle-subtle'),F),1,UPPER+['pelvis'],False)
        # knees out and forward, shins hanging beside the girth, heels down
        for sd,b in((-1,'l'),(1,'r')):
            m=m.mix(s.still(s.clip('idle-subtle'),F),1,['thigh_'+b,'calf_'+b,'foot_'+b,'ball_'+b],False).turn('thigh_'+b,RT,34).turn('thigh_'+b,[0,0,1],sd*29).turn('calf_'+b,RT,-40).turn('foot_'+b,RT,6)
        return m.turn('spine_01',RT,-lean+sway*sn).turn('spine_03',RT,sway*.6*cs).turn('neck_01',RT,lean*.6)
    def rein(s,D,p,w=1.): s.reach(D,p,'l',p[:,0]+np.array([-.07,.26,-.33]),[.5,.6,-.5],pole=[-1.,-.45,.25],hold=2,w=w)
    def horseman(s,carry,rest,ease,walk,run,acts,left=True):
        """rest/ease/walk/run: (point, axis) of the right fist from the chest; acts: slot -> (Mo or None, way, axes, secs)"""
        o={}; P=[.8,-.6,.5]
        def rh(at,ax,pole=P):
            def fix(D,p):
                if left: s.rein(D,p)
                s.reach(D,p,'r',s.chest(p,*(np.asarray(at).T if np.ndim(at)>1 else at)),ax,pole=pole,hold=2)
            return fix
        F=40; o['ready']=s.give(s.saddle(F,3,1.2),2.8,True,carry,rh(*rest),None); o['ease']=s.give(s.saddle(F,-1,1.0),3.2,True,carry,rh(*ease),None)
        o['walk']=s.give(s.saddle(20,1,3.0),1.0,True,carry,rh(*walk),None); o['run']=s.give(s.saddle(18,16,5.0),.55,True,carry,rh(*run),None)
        o['brace']=o['ready']; o['panic']=s.give(s.saddle(18,20,5.0),.55,True,carry,rh(*run),None)
        o['cheer']=s.give(s.saddle(30,-4,2.),1.3,True,carry,rh(s.keys(30,[(0,(.52,.20,-.22)),(.5,(.50,.34,-.22)),(1,(.52,.20,-.22))]) if s.kit=='lancer' else s.keys(30,[(0,(.30,.40,-.08)),(.5,(.28,.55,-.06)),(1,(.30,.40,-.08))]),[.04,1,-.06],[1.,-.1,.3] if s.kit=='lancer' else [.9,.1,.4]),None)
        for k,(turns,way,ax,secs) in acts.items():
            F=len(way); m=s.saddle(F,3)
            for b,axis,deg in turns: m=m.turn(b,axis,deg)
            o[k]=s.give(m,secs,False,carry,rh(way,ax,[.9,-.3,.5]),None)
        u=np.linspace(0,1,14); w=ss(0,.18,u)*(1-ss(.45,1,u)); o['hit']=s.give(s.saddle(14,3).turn('spine_01',RT,24*w).turn('spine_03',UP,16*w).turn('head',RT,14*w),.55,False,carry,rh(*rest),None); o['down']=o['hit']
        for k,(ln,sd) in(('back',(-50,18)),('front',(62,-10)),('slump',(48,30))):
            # the arms go wide of the beast: the weapon falls along its side, never across it
            F=30; u=np.linspace(0,1,F); w=ss(0,.6,u); v=ss(0,.34,u)[:,None]; way=np.array(rest[0])*(1-v)+np.array([.62,-.20,-.14])*v; ax=np.array(rest[1],float)*(1-v)+np.array([.20,-.06,-1] if s.kit=='lancer' else [.42,-.66,-.62])*v
            def drop(D,p,way=way,ax=ax,v=v):
                g=p[:,0]+np.array([-.07,.26,-.33]); s.reach(D,p,'l',g*(1-v)+s.chest(p,-.60,-.20,-.10)*v,None,pole=[-1.,-.35,.25],hold=2); s.reach(D,p,'r',s.chest(p,*way.T),ax,pole=P,hold=2)
            m=s.saddle(F,3).turn('spine_01',RT,-ln*.55*w).turn('spine_02',[0,0,1],sd*w).turn('spine_03',RT,-ln*.35*w).turn('neck_01',RT,-ln*.4*w); o[k]=s.give(m,1.2,False,carry,drop,None)
        return o
    def lancer(s):
        s.arm_with('lancer')
        carry=lambda D,p:[s.held(D,p,'r',0),s.shield(D,p),s.held(D,p,'r',0),s.held(D,p,'r',0)]; F=30; u=np.linspace(0,1,F); th=ss(.02,.17,u)*(1-ss(.18,.31,u)); hi=ss(.17,.31,u)*(1-ss(.50,.95,u)); R0=(.40,-.07,-.10); A0=(-.09,.02,-1)
        way=s.keys(F,[(0,R0),(.17,(.41,-.05,.08)),(.31,(.30,.02,-.44)),(.44,(.30,.01,-.40)),(1,R0)]); hiw=s.keys(F,[(0,R0),(.17,(.33,.28,.12)),(.31,(.22,.10,-.44)),(.44,(.22,.06,-.38)),(1,R0)]); ax2=s.keys(F,[(0,A0),(.17,(-.05,-.22,-1)),(.31,(-.05,-.42,-1)),(.45,(-.05,-.35,-1)),(1,A0)])
        tr=[('spine_01',UP,-12*th+20*hi),('spine_01',RT,6*th-20*hi),('spine_03',UP,-10*th+16*hi)]
        return s.horseman(carry,(R0,A0),((.55,-.20,-.24),(-.04,1,-.04)),((.55,-.20,-.24),(-.04,1,-.02)),((.40,-.06,-.09),(-.09,.0,-1)),{'actA':(tr,way,[-.06,-.05,-1],1.15),'actB':(tr,hiw,ax2,1.2),'actC':(tr,way,[-.06,-.05,-1],1.15)})
    def rider(s):
        s.arm_with('rider')
        carry=lambda D,p:[s.held(D,p,'r',18),s.shield(D,p),s.held(D,p,'r',18),s.held(D,p,'r',18)]; F=32; u=np.linspace(0,1,F); th=ss(.02,.18,u)*(1-ss(.18,.32,u)); hi=ss(.18,.32,u)*(1-ss(.50,.95,u)); R0=(.31,-.12,-.22); A0=(.06,.95,-.25)
        cut=s.keys(F,[(0,R0),(.18,(.36,.34,.14)),(.32,(.40,-.16,-.36)),(.46,(.30,-.36,-.10)),(.6,(.34,-.30,.06)),(1,R0)]); axc=s.keys(F,[(0,A0),(.18,(.10,.62,.78)),(.32,(.18,-.25,-1)),(.46,(.05,-.95,-.2)),(.6,(.1,-.6,.6)),(1,A0)])
        side=s.keys(F,[(0,R0),(.18,(.02,.10,-.36)),(.32,(.50,.02,-.26)),(.46,(.52,-.02,.04)),(1,R0)]); axs=s.keys(F,[(0,A0),(.18,(-.8,.55,.2)),(.32,(.55,.05,-.9)),(.46,(.9,.2,.3)),(1,A0)])
        tr=[('spine_01',UP,-12*th+18*hi),('spine_01',RT,8*th-16*hi),('spine_02',[0,0,1],-14*hi),('spine_03',UP,-12*th+16*hi)]; tr2=[('spine_01',UP,16*th-20*hi),('spine_03',UP,14*th-18*hi),('spine_02',[0,0,1],-10*hi)]
        thr=s.keys(F,[(0,R0),(.18,(.33,-.02,.14)),(.32,(.24,-.02,-.50)),(.46,(.25,-.04,-.44)),(1,R0)]); axt=s.keys(F,[(0,A0),(.18,(-.05,.0,-1)),(.32,(-.05,-.30,-1)),(.46,(-.05,-.25,-1)),(1,A0)])
        return s.horseman(carry,(R0,A0),((.31,-.30,-.26),(.10,1,-.04)),((.31,-.28,-.26),(.10,1,-.02)),((.33,.08,-.12),(.04,.70,-.72)),{'actA':(tr,cut,axc,1.2),'actB':(tr2,side,axs,1.2),'actC':(tr,thr,axt,1.15)})
    def horsebow(s):
        s.arm_with('horsebow')
        legs=lambda F:s.saddle(F,2); U=s.archer(legs); o={}
        for k,(m,secs,loop,carry,fix) in U.items(): m.root[:]=s.SEAT; o[k]=s.give(m,secs,loop,carry,fix,None,'lr')
        left=lambda D,p:s.reach(D,p,'l',s.chest(p,-.20,-.30,-.30),[.10,.72,-.68],pole=[-.8,-.7,.4],hold=2); c=s.bowed(0,0); F=40
        for k,F,ln,sw,secs in(('ease',40,-1,1.,3.2),('walk',20,1,3.,1.0),('run',18,16,5.,.55),('panic',18,20,5.,.55)): o[k]=s.give(s.saddle(F,ln,sw),secs,True,c,left,None)
        r=s.rider(); s.arm_with('horsebow')
        for k in('cheer','hit','down','back','front','slump','actB'): 
            o[k]=s.again(r['actA' if k=='actB' else k],c,left)
        o['brace']=o['ready']; return o
    def horsegun(s):
        s.arm_with('horsegun')
        legs=lambda F:s.saddle(F,2); U,stock,hold,PORT,AX0,pp,pl=s.shot(legs,.30); o={}
        for k,(m,secs,loop,carry,fix) in U.items(): m.root[:]=s.SEAT; o[k]=s.give(m,secs,loop,carry,fix,None)
        slope=lambda D,p:(s.rein(D,p),s.reach(D,p,'r',s.chest(p,.24,-.28,-.22),[.0,.95,-.31],pole=[.8,-.8,.1],hold=2))
        for k,F,ln,sw,secs in(('ease',40,-1,1.,3.2),('walk',20,1,3.,1.0),('run',18,16,5.,.55),('panic',18,20,5.,.55)): o[k]=s.give(s.saddle(F,ln,sw),secs,True,stock(),slope,None)
        r=s.rider(); s.arm_with('horsegun')
        for k in('cheer','hit','down','back','front','slump','actB'):
            o[k]=s.again(r['actA' if k=='actB' else k],stock(),None)
        o['brace']=o['ready']; return o
