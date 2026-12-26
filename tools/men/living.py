"""How people really move. Walks, runs, waiting, falling and getting up come from recordings of real people (bvh.py);
the blows are built the way a body delivers them: the weight goes back and then forward over feet that hold the ground,
the hips turn first, then the trunk, the shoulder, the hand, and last of all the weapon; the eyes stay on the enemy; what
is carried has a weight and comes a little after. No key where everything stops: every way is one smooth curve."""
import numpy as np, body as B, bvh
from scipy.spatial.transform import Rotation as Ro
from scipy.ndimage import gaussian_filter1d
from scipy.interpolate import Akima1DInterpolator
BI=B.BI; UP=np.array([0,1.,0]); RT=np.array([1.,0,0]); FW=np.array([0,0,-1.])
def unit(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def mv(R,v): return np.einsum('...ij,...j->...i',R,v)
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
def curve(F,keys,loop=False,at=None,soft=.9):
    """one smooth way through [(progress, value or vector), ...]; it starts and ends at rest (or closes on itself)"""
    t=np.array([k[0] for k in keys],float); v=np.array([k[1] for k in keys],float); N=481; g=np.linspace(0,1,N)
    if loop: tt=np.r_[t-1,t,t+1]; vv=np.concatenate([v,v,v])
    else: tt=np.r_[t[0]-.2,t[0]-.1,t,t[-1]+.1,t[-1]+.2]; vv=np.concatenate([v[:1],v[:1],v,v[-1:],v[-1:]])
    y=Akima1DInterpolator(tt,vv,method='makima')(g); y=gaussian_filter1d(y,soft*N/36,axis=0,mode='nearest'); u=(np.arange(F)/F if loop else np.linspace(0,1,F)) if at is None else np.clip(at,0,1)
    i=np.clip(u*(N-1),0,N-1); j=np.minimum(i.astype(int),N-2); w=i-j; w=w if y.ndim==1 else w[:,None]; return y[j]*(1-w)+y[j+1]*w
def late(x,lag,dt,loop):
    """the same, a little after: what is heavy follows (two soft steps of `lag` seconds each)"""
    if lag<=0: return x
    a=1-np.exp(-dt/lag); n=len(x); y=np.concatenate([x,x,x]) if loop else np.concatenate([np.repeat(x[:1],8,0),x]); 
    for _ in range(2):
        z=y.copy()
        for i in range(1,len(y)): z[i]=z[i-1]+(y[i]-z[i-1])*a
        y=z
    return y[2*n:] if loop else y[8:]
def rot(ax,deg): return Ro.from_rotvec(np.radians(np.asarray(deg,float))[:,None]*np.asarray(ax,float)).as_matrix()
def mean_rot(R): u,_,v=np.linalg.svd(R.mean(0)); return u@np.diag([1,1,np.linalg.det(u@v)])@v
def part(R,k): return Ro.from_rotvec(Ro.from_matrix(R).as_rotvec()*k).as_matrix()
class Stage:
    def __init__(s,mk,Mo): s.k=mk; s.r=mk.r; s.Mo=Mo; s.c={}; s.strides={}
    def mo(s,D,p,fps=30.):
        """from turns in the world to a movement"""
        L=D.copy()
        for b in range(1,22): L[:,b]=np.swapaxes(D[:,s.r.par[b]],1,2)@D[:,b]
        q=Ro.from_matrix(L.reshape(-1,3,3)).as_quat().reshape(len(D),22,4)
        for f in range(1,len(q)): sg=np.sign((q[f]*q[f-1]).sum(1)); sg[sg==0]=1; q[f]*=sg[:,None]
        return s.Mo(q,p[:,0].copy(),fps)
    def play(s,name,fps):
        if (name,fps) not in s.c: s.c[name,fps]=bvh.play(s.r,name,fps)
        return s.c[name,fps]
    def face(s,D,p,yaw):
        R=B.rot(UP,yaw); c=p[len(p)//2,0]*[1,0,1]; return R@D,(p-c)@R.T
    def take(s,name,t0,t1,fps=30,turn=None):
        """a piece of a recording, turned to face the enemy (as he stands on the whole, or as he does `turn` seconds in)"""
        D,p=s.play(name,fps); i0,i1=int(t0*fps),min(len(D),int(t1*fps)+1); D,p=D[i0:i1],p[i0:i1]; h=p[:,BI['thigh_r']]-p[:,BI['thigh_l']]; h=h.mean(0) if turn is None else h[int(turn*fps)]; D,p=s.face(D,p,np.arctan2(h[2],h[0])); return D.copy(),p.copy()
    def cycle(s,name,t0,t1,F,label=None):
        """one stride out of a walk or a run, closed on itself, going nowhere: it begins as the left foot comes down"""
        D,p=s.play(name,120); i0,i1=int(t0*120),min(len(D),int(t1*120)); D,p=D[i0:i1],p[i0:i1]; go=p[-1,0]-p[0,0]; D,p=s.face(D,p,-np.arctan2(-go[0],-go[2])); q=p-p[:,:1]*[1,0,1]; N=len(p); best=None
        # where he is again just as he was, and moving just as he moved
        X=np.concatenate([q.reshape(N,-1),np.gradient(q,axis=0).reshape(N,-1)*9],1)
        for n in range(56,min(190,N-3)):
            d=np.sqrt(((X[n:]-X[:-n])**2).mean(1)); i=int(d.argmin()); k=d[i]+.0001*n
            if best is None or k<best[0]: best=(k,i,n)
        _,a,n=best; m=s.mo(D[a:a+n+1],p[a:a+n+1],120.); u=np.linspace(0,1,n+1)
        # what is left between the end and the beginning is spread over the whole stride
        for k in range(22):
            d=(Ro.from_quat(m.q[0,k])*Ro.from_quat(m.q[-1,k]).inv()).as_rotvec(); m.q[:,k]=(Ro.from_rotvec(d[None]*(u-.5)[:,None])*Ro.from_quat(m.q[:,k])).as_quat()
        far=m.root[-1]-m.root[0]; m.root=m.root-far*(u-.5)[:,None]; m.root[:,[0,2]]-=m.root[:,[0,2]].mean(0); s.strides[label or name]=(float(np.hypot(far[0],far[2])),n/120.)
        # it begins as the left foot comes down: where that foot is farthest ahead
        z=gaussian_filter1d(q[a:a+n,BI['foot_l'],2],4,mode='wrap'); i=(np.arange(F)/F*n+int(z.argmin()))%n; o=m.at(i/120.); o.fps=30.; return o
    def closed(s,m):
        """the end brought gently back to the beginning"""
        F=m.F; u=np.linspace(0,1,F+1)[:-1]; w=ss(0,1,u); q=m.q.copy()
        for k in range(22): d=(Ro.from_quat(m.q[0,k])*Ro.from_quat(m.q[-1,k]).inv()).as_rotvec(); q[:,k]=(Ro.from_rotvec(d[None]*w[:,None])*Ro.from_quat(m.q[:,k])).as_quat()
        return s.Mo(q,m.root+(m.root[0]-m.root[-1])[None]*w[:,None],m.fps)
    def feet(s,D,p,where=None,loop=False):
        """the feet stay where they stand: ankle and foot as in `where` (D,p of one pose), the knees follow the hips"""
        D0,p0=where if where is not None else (D[:1],p[:1])
        for m in 'lr':
            f,b,t,c=(BI[x+m] for x in('foot_','ball_','thigh_','calf_')); A=np.broadcast_to(p0[0,f],(len(D),3)).copy(); k0=unit(p0[0,c]-p0[0,t]*.5-p0[0,f]*.5); pole=mv(D[:,0]@D0[0,0].T,k0)*.5+k0*.5; s.k.cl.bend(D,p,m,A,pole*.4); D[:,f]=D0[0,f]; D[:,b]=D0[0,b]; p[:,b]=p[:,f]+mv(D[:,f],s.r.pos[b]-s.r.pos[f])
        return D,p
    def alive(s,base,name,t0,secs,F,amp=1.,legs=True):
        """a stance (one pose) with the small life of somebody who really stands: the weight that shifts, the breath, the
        glances, taken from a recording and laid on it"""
        D,p=s.take(name,t0,t0+secs*1.0); m=s.closed(s.mo(D,p)); m=m.at(np.arange(F)/F*m.dur); q=np.empty_like(m.q)
        for k in range(22):
            R=Ro.from_quat(m.q[:,k]); d=R.mean().inv()*R; q[:,k]=(Ro.from_quat(base.q[0,k])*Ro.from_rotvec(d.as_rotvec()*(amp if k>0 else amp*.8))).as_quat()
        r=base.root[:1]+(m.root-m.root.mean(0))*amp; o=s.Mo(q,r); D,p=s.k.fk(o)
        if legs: D0,p0=s.k.fk(s.Mo(base.q[:1],base.root[:1])); s.feet(D,p,(D0,p0))
        return s.mo(D,p)
    # ------------------------------------------------------------ a body at work
    def work(s,base,F,secs,pel=None,yaw=None,pitch=None,roll=None,trunk=None,bow=None,side=None,step=None,heel=(None,None),look=.85,lag=.035,nod=None,loop=False):
        """a movement made on a stance. Tracks are arrays of F: pel (F,3) where the hips go, yaw/pitch/roll of the hips, trunk
        (turn), bow (forward +) and side of the back, each joint a little after the one below; step (F,3) the left foot; heel
        the heels, degrees off the ground (left, right). look: how much the head stays on the enemy"""
        z=np.zeros(F); T=lambda x:z if x is None else np.asarray(x,float); dt=secs/(F if loop else F-1); D,p=s.k.fk(s.Mo(np.repeat(base.q[:1],F,0),np.repeat(base.root[:1],F,0))); D0,p0=D[:1].copy(),p[:1].copy()
        H=rot(UP,T(yaw))@rot(RT,-T(pitch))@rot(FW,T(roll)); L0=[np.swapaxes(D0[:,s.r.par[b]],1,2)@D0[:,b] for b in range(1,22)]
        D[:,0]=H@D0[:,0]; p[:,0]=p0[:,0]+(0 if pel is None else pel)
        tr,bo,si=T(trunk),T(bow),T(side); parts={'spine_01':(.30,1),'spine_02':(.35,2),'spine_03':(.35,3)}
        for b in range(1,22):
            n=s.r.names[b]; q=s.r.par[b]; L=np.repeat(L0[b-1],F,0)
            if n in parts: k,i=parts[n]; l=late(np.stack([tr,bo,si],1),lag*i*.5,dt,loop)*k; L=L@np.eye(3); D[:,b]=D[:,q]@L; C=D[:,b]; D[:,b]=rot(UP,l[:,0])@rot(RT,-l[:,1])@rot(FW,l[:,2])@C
            else: D[:,b]=D[:,q]@L
            p[:,b]=p[:,q]+mv(D[:,q],s.r.pos[b]-s.r.pos[q])
        # the head: it stays on the enemy while the trunk turns under it
        c=BI['spine_03']; n_,h=BI['neck_01'],BI['head']; away=D[:,c]@D0[:,c].swapaxes(1,2); back=part(away.swapaxes(1,2),look); half=part(back,.5); D[:,n_]=half@D[:,n_]; p[:,h]=p[:,n_]+mv(D[:,n_],s.r.pos[h]-s.r.pos[n_]); D[:,h]=back@D[:,h]
        if nod is not None: D[:,h]=rot(RT,-T(nod))@D[:,h]
        for m,he in(('l',heel[0]),('r',heel[1])):
            f,b,t,c=(BI[x+m] for x in('foot_','ball_','thigh_','calf_')); he=T(he); Rf=rot(RT,-he); st=step if (m=='l' and step is not None) else np.zeros((F,3)); ball=p0[0,b]+st; A=ball+mv(Rf,(p0[0,f]-p0[0,b])[None]); k0=unit(p0[0,c]-p0[0,t]*.5-p0[0,f]*.5); pole=mv(part(H,.6),np.broadcast_to(k0,(F,3))); s.k.cl.bend(D,p,m,A,pole*.4); D[:,f]=Rf@D0[:,f]; D[:,b]=D0[:,b]; p[:,b]=p[:,f]+mv(D[:,f],s.r.pos[b]-s.r.pos[f])
        return s.mo(D,p)
    def spring(s,F,secs,hz,damp,delay=0.):
        """struck: how a thing on a spring goes away and comes back (1 at its farthest)"""
        t=np.maximum(np.linspace(0,secs,F)-delay,0); w=2*np.pi*hz; y=np.exp(-damp*w*t)*np.sin(w*np.sqrt(1-damp**2)*t); return y/max(np.abs(y).max(),1e-6)
