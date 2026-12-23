"""What the men are made of: skin, clothes, armour, hair, all cut and swollen from the same body, so
everything fits and bends with it. build(rig data) -> {name: Part}. Slots: 0 its colour, 1 trim,
2 lining, 3 lips, 4 white of the eye, 5 iris, 6 brows, 7 dark."""
import numpy as np, body as B, clear as C
from mesh import Part, grid, normals, seen, cKDTree
BI=B.BI; NB=len(B.BONES)
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
def bump(x,c,w): return np.exp(-((np.asarray(x,float)-c)/w)**2)
def one(n,b): w=np.zeros((n,NB)); w[:,BI[b]]=1; return w
class Man:
    def __init__(s,V,J,M,rig):
        s.J=J; s.r=rig; s.P0=rig.P; _,_,F,_,G=B.obj(); T=np.array([t for f,g in zip(F,G) if g=='body' for t in((f[0],f[1],f[2]),(f[0],f[2],f[3]))])
        s.balls=np.array([t for f,g in zip(F,G) if g in('helper-l-eye','helper-r-eye') for t in((f[0],f[1],f[2]),(f[0],f[2],f[3]))])
        W=np.zeros((len(V),NB)); W[:,:22]=M; s.V=V; s.Wall=W
        occ=np.vstack([T,s.balls]); k=seen(V,occ,90)[:len(T)]
        # whole patches only: a triangle hidden among seen ones stays
        nb=np.zeros(len(V)); np.add.at(nb,T[k].ravel(),1); k=k|((nb[T]>0).sum(1)>=2)
        s.body=Part(V,T[k],W).tidy(); s.measure()
        # the face: lips and lids
        w=B.weights(); L=np.zeros(len(V))
        for n in w:
            if n.startswith('oris'):
                for i,x in w[n]: L[i]+=x
        s.lipw=L
    def arm(s,P,W):
        """along the arm: 0 shoulder, 1 elbow, 2 wrist, more on the hand; below 0 on the trunk"""
        t=np.full(len(P),-1.); best=np.zeros(len(P))
        for m in 'lr':
            a,b,c=s.P0['upperarm_'+m],s.P0['lowerarm_'+m],s.P0['hand_'+m]; w=W[:,[BI['upperarm_'+m],BI['lowerarm_'+m],BI['hand_'+m]]].sum(1); k=(w>best)&(w>.02); u=b-a; v=c-b; tu=((P-a)@u)/(u@u); tv=((P-b)@v)/(v@v); x=np.where((tv>0)&(tu>.8),1+np.maximum(tv,0),np.minimum(tu,1.)); t[k]=x[k]; best[k]=w[k]
        return t
    def measure(s):
        b=s.body; s.at=s.arm(b.P,b.W); s.y=b.P[:,1]; s.wa=s.armw(b.W); s.legw=b.W[:,[BI[n+m] for n in('thigh_','calf_','foot_','ball_') for m in 'lr']].sum(1)
    def armw(s,W): return W[:,[BI[n+m] for n in('upperarm_','lowerarm_','hand_') for m in 'lr']].sum(1)
    def neck(s,P,dy=0.): return 1.462+dy+.42*(P[:,2]+.02)-P[:,1]            # > 0 below the collar
    # ---------------------------------------------------------------- skin
    def head(s,fine=False):
        b=s.body; k=np.minimum(-s.neck(b.P,-.045)*1.,.12-np.abs(b.P[:,0])); k=np.where(b.P[:,1]<1.38,-1,k); h=b.cut(k); P=h.P
        # lips: what the mouth muscle moves, near the line of the mouth
        d,i=cKDTree(s.V).query(P); lp=s.lipw[i]; m=((P[:,0]/.0255)**2+((P[:,1]-1.5665)/.0098)**2<1)&(P[:,2]<-.135); h.slot[m]=3
        # stubble, brows and shade of the sockets
        h.shade*=1-.16*bump(np.abs(P[:,0]),.029,.017)*bump(P[:,1],1.637,.011)*(P[:,2]<-.10)
        h.N=normals(h.P,h.T); return h
    def eyes(s,level):
        """white, iris and pupil: rings on the ball of the eye, fewer the farther he is"""
        o=None
        if level==2: return None
        for g in 'lr':
            c=s.J[g+'-eye']; R=.0172; rows=[];sl=[]; n={3:14,0:8,1:6}[level]; f=np.arange(n)*2*np.pi/n
            for a,q in {3:((.02,7),(.17,7),(.18,5),(.41,5),(.42,4),(1.15,4)),0:((.02,7),(.24,7),(.25,5),(.44,5),(.45,4),(1.1,4)),1:((.05,7),(.50,7),(.51,4),(1.05,4))}[level]:
                rows.append(np.stack([c[0]+R*np.sin(a)*np.cos(f),c[1]+R*np.sin(a)*np.sin(f),c[2]-R*np.cos(a)+0*f],1)); sl.append(np.full(n,q))
            p=grid(rows,np.repeat(one(1,'head'),len(rows)*n,0),np.array(sl),flip=True); k=p.P-c; p.N=k/np.linalg.norm(k,axis=1,keepdims=True); sl=np.array(sl).ravel()[p.T]; p.T=p.T[(sl==sl[:,:1]).all(1)]; o=p if o is None else o+p
        return o
    def brows(s,level):
        if level==2: return None
        b=s.body; P=b.P[(b.P[:,2]<-.09)&(b.P[:,1]>1.62)&(b.P[:,1]<1.69)]; t=cKDTree(P[:,:2]); o=None; f=1. if s.J is s.r.J else .72
        for sx in(-1,1):
            q=[(.0125,1.6500),(.0200,1.6535),(.0300,1.6560),(.0400,1.6555),(.0490,1.6515),(.0550,1.6465)]; q=q if level!=1 else q[::2]+q[-1:]; pt=[]
            for x,y in q: d,i=t.query([sx*x,y],k=5); w=1/(d+1e-4); pt.append([sx*x,y,(P[i,2]*w).sum()/w.sum()-.0006])
            r=np.interp(np.linspace(0,1,len(q)),[0,.25,.6,1],[.0034,.0042,.0034,.0010])*f; p=s.tube(pt,r,{'head':1.},6 if level!=1 else 4,sq=.55); p.slot[:]=6; o=p if o is None else o+p
        return o
    def limb(s,k): return s.body.cut(k)
    def bare(s):
        """trunk and arms of who wears nothing above the belt, in one skin"""
        b=s.body; return b.cut(np.minimum.reduce([s.neck(b.P,.0),np.where(s.wa>.02,(1.97-s.at)*.25,1.),np.where(s.wa>.02,1.,s.y-1.0)]))
    def hands(s): return s.body.cut(np.minimum(s.at-1.90,1))
    # ---------------------------------------------------------------- clothes
    def shell(s,k,thick,it=8,keep=None):
        p=s.body.cut(k); return p.smooth(it,.5,None if keep is None else keep(p)).swell(thick(p) if callable(thick) else thick)
    def trunk(s,t=.020,low=1.030,hole=.55,collar=0.,it=22,shape=None):
        b=s.body; k=np.minimum.reduce([s.neck(b.P,collar),(hole-s.wa)*.12,b.P[:,1]-low]); p=s.shell(k,lambda p:t+.012*ss(1.12,.98,p.P[:,1]),it)
        # the cloth bridges the hollow of the back and hangs straight from the chest
        P=p.P; belly=bump(P[:,1],1.13,.12); P[:,2]+=np.where(P[:,2]>0,.012,-.010)*belly; P[:,0]*=1+.05*belly
        if shape: shape(p)
        p.N=None; return p
    def sleeves(s,t0=.016,t1=.013,a=-.10,b=2.02,it=14,wrinkle=.0035,flare=0.):
        q=s.body; k=np.minimum((s.wa-.34)*.12 if a<0 else (s.at-a)*.25,(b-s.at)*.25); p=q.cut(k); p.smooth(it); x=s.arm(p.P,p.W); f=np.where(p.P[:,0]>0,1,1.7)
        p.swell(t0*(.45+.55*ss(.02,.26,x))+(t1-t0)*ss(.1,1.9,x)+flare*ss(1.2,2.0,x)+wrinkle*np.sin(x*26*f+p.P[:,2]*30)*ss(.1,.4,x)*(1-ss(1.75,1.95,x))+.004*bump(x,1.0,.16)); return p
    def waist(s,a):
        """how far the belly stands out at the belt, by angle (over a shirt)"""
        if not hasattr(s,'_w'):
            p=s.trunk(); q=p.P[(p.P[:,1]>1.03)&(p.P[:,1]<1.075)]; t=np.arctan2(q[:,2]-.006,q[:,0]); r=np.hypot(q[:,0],q[:,2]-.006); g=np.linspace(-np.pi,np.pi,49); v=np.array([r[np.abs((t-x+np.pi)%(2*np.pi)-np.pi)<.16].max() for x in g]); v=(v+v[::-1][np.argsort(np.argsort(g))]*0)/1; s._w=(g,v)
        g,v=s._w; return np.interp((np.asarray(a)+np.pi)%(2*np.pi)-np.pi,g,v)
    def fall(s,y,a,out=0.):
        """the surface every skirt hangs along, whatever it is: points at height y, angle a, `out` metres outside of it.
        Skirts worn one over the other differ only by `out`, so they never meet"""
        u=np.maximum(0,C.BELT-np.asarray(y,float)); r=s.waist(a)-.004+(.007+out)*ss(-.012,.055,C.BELT-np.asarray(y,float)); q=1+.05*np.abs(np.sin(2*np.asarray(a)))*ss(0,.10,u); e=u+.05*ss(0,.10,u)
        return np.stack([np.cos(a)*(r+.145*e)*q,np.broadcast_to(y,np.shape(a)).astype(float),np.sin(a)*(r+np.where(np.sin(a)<0,.075,.125)*e)*q+.006],-1)
    def on_panels(s,P):
        W=np.zeros((len(P),NB)); k=P[:,1]>=C.BELT; W[k,BI['pelvis']]=1; W[~k,BI['sk_fm']:BI['sk_fm']+8]=C.panel_weights(P[~k,0],P[~k,2]); return W
    def skirt(s,y1,out=0.,y0=1.05,n=48,folds=9,deep=.012,trim=.035,rows=8,flap=.07,lining=True):
        """hangs from the belt: a ring of cloth in folds, carried by the eight panels that the legs push (clear.py)"""
        a=np.arange(n)*2*np.pi/n; ys=sorted(set(np.round(list(np.linspace(y0,y1,rows))+([C.BELT] if y0>C.BELT else [])+[y1+trim,y1+trim+.002],4)),reverse=True); R=[];S=[];Fl=[]
        for y in ys:
            h=(y0-y)/(y0-y1); f=1+.5*(np.sin(a*folds)+.45*np.sin(a*(folds*2-3)+1.3))/1.45 if folds else 0*a; R.append(s.fall(y,a,out+deep*2*ss(.10,1,h)*f)); S.append(np.full(n,1 if y<=y1+trim+1e-4 else 0)); Fl.append(np.full(n,flap*h*h))
        R=np.array(R); p=grid(R,s.on_panels(R.reshape(-1,3)),np.array(S),np.array(Fl))
        if lining:
            # the dark inside, high up where the legs begin: who looks up under it finds no hole, and no leg pushes it out
            y=.885; k=np.arange(0,n,3); q=[s.fall(y,a[k],out-.032)]; c=np.array([[0,y+.02,.006]]); q=np.concatenate([q[0],c]); m=len(k); T=np.array([(i,m,(i+1)%m) for i in range(m)]); W=s.on_panels(q); W[-1]=0; W[-1,BI['pelvis']]=1; d=Part(q,T,W,2)
            if normals(q,T)[:,1].mean()>0: d.T=d.T[:,::-1]
            p=p+d; p.shade[-len(q):]=.9; p.keep=True
        return p
    def hose(s,t=.009,y0=1.06,y1=.075,it=12,puff=None):
        b=s.body; k=np.minimum(y0-b.P[:,1],b.P[:,1]-y1); k=np.where(s.at>.2,-1,k); p=b.cut(k); p.smooth(it); p.swell(t if puff is None else puff(p)); return p
    def leg_axis(s,P):
        """angle round the leg and middle of it at that height"""
        c=np.zeros((len(P),2)); 
        for m,sd in(('l',P[:,0]<0),('r',P[:,0]>=0)):
            a,b,d=s.P0['thigh_'+m],s.P0['calf_'+m],s.P0['foot_'+m]; y=P[:,1]; t=np.clip((a[1]-y)/(a[1]-b[1]),0,1)[:,None]; u=np.clip((b[1]-y)/(b[1]-d[1]),0,1)[:,None]; q=(a*(1-t)+b*t)*(y>b[1])[:,None]+(b*(1-u)+d*u)*(y<=b[1])[:,None]; c[sd]=q[sd][:,[0,2]]
        return c
    def capped(s,p):
        # one tip, not five toes: the front of the foot is smoothed over, then drawn out to its length again
        for sd in(p.P[:,0]<0,p.P[:,0]>=0):
            # (every point goes where its direction from the ball of the foot meets a rounded cap)
            toe=np.flatnonzero(sd&(p.P[:,1]<.12)&(p.P[:,2]<-.085)); q=p.P[toe]; f=q[q[:,2]<-.11]; xc,xw=(f[:,0].min()+f[:,0].max())/2,np.ptp(f[:,0])/2; z0=q[:,2].min(); c=np.array([xc,.026,-.115]); side=np.sign(xc); d=q-c; d[:,2]=np.minimum(d[:,2],0); r=np.stack([np.full(len(q),xw*.98),np.where(d[:,1]>0,.034,.024),np.full(len(q),-(z0-c[2]))],1); l=np.linalg.norm(d/r,axis=1); cap=c+d/np.maximum(l,1e-6)[:,None]; cap[:,2]+=.016*np.clip((cap[:,0]-xc)*side/xw,0,1); w=ss(-.095,-.130,q[:,2])[:,None]; p.P[toe]=q*(1-w)+cap*w
            p.smooth(6,.5,1-np.where(sd,ss(-.08,-.12,p.P[:,2])*ss(.13,.09,p.P[:,1]),0))
    def boots(s,top=.40,t=.016,cuff=True,point=0.):
        b=s.body; p=b.cut(np.where(s.legw>.2,top-b.P[:,1],-1)); P=p.P; foot=ss(.10,.05,P[:,1]); p.smooth(34,.5,1-ss(.14,.07,P[:,1])*.98-.0); p.smooth(5)
        s.capped(p)
        p.swell(t+.004*foot)
        P=p.P; y=P[:,1]; f=y<.055; P[f,1]=np.maximum(P[f,1]*.9,.004); w=ss(-.10,-.22,P[:,2]); P[:,2]-=point*w; P[:,1]=np.maximum(P[:,1],.003); p.N=None
        p.slot[P[:,1]<.017]=7; k=p.P[:,1]; p.shade*=1-.25*bump(k,.10,.02)
        if cuff:
            c=s.body.cut(np.where(s.legw>.2,np.minimum(top+.004-s.body.P[:,1],s.body.P[:,1]-(top-.062)),-1)); c.smooth(8); q=c.P[:,1]; c.swell(t+.007+.010*ss(top-.062,top,q)); c.slot[:]=1; p=p+c.lip(.010)
        return p
    # ---------------------------------------------------------------- armour
    def as_body(s,p,k=26):
        """weights taken from the body beneath: a plate that sits on a joint gives with it instead of cutting into it"""
        d,i=cKDTree(s.V).query(p.P,k=k); w=1/(d+.01)**2; p.W=(s.Wall[i]*w[...,None]).sum(1)/w.sum(1)[:,None]; return p
    def ball(s,c,ax,r,h0,h1,bones,n=16,m=5,squash=(1,1),off=0.,slot=0,arc0=None):
        """a cap of plate round the axis ax: from h0 to h1 (1 the top, 0 the rim)"""
        ax=ax/np.linalg.norm(ax); x=np.cross(ax,[0,0,1.]); x/=np.linalg.norm(x); z=np.cross(x,ax); a=np.arange(n)*2*np.pi/n; R=[]
        for h in np.cos(np.linspace(np.arccos(min(h1,.99999)),np.arccos(h0),m)):
            q=np.sqrt(max(0,1-h*h)); R.append(c+ax*(h*r[1]+off)+np.outer(np.cos(a)*q*r[0]*squash[0],x)+np.outer(np.sin(a)*q*r[0]*squash[1],z))
        w=np.zeros((m*n,NB)); 
        for b,k in bones.items(): w[:,BI[b]]=k
        p=grid(R,w,slot); C=c+ax*off*.3; 
        if ((normals(p.P,p.T)*(p.P-C)).sum(1)).mean()<0: p.T=p.T[:,::-1]
        return p
    def band(s,c,ax,r0,r1,h0,h1,bones,n=16,squash=(1,1),slot=0,m=3,bulge=0.):
        ax=ax/np.linalg.norm(ax); x=np.cross(ax,[0,0,1.]); x/=np.linalg.norm(x); z=np.cross(x,ax); a=np.arange(n)*2*np.pi/n; R=[]
        for t in np.linspace(0,1,m): q=r0+(r1-r0)*t+bulge*np.sin(np.pi*t); R.append(c+ax*(h0+(h1-h0)*t)+np.outer(np.cos(a)*q*squash[0],x)+np.outer(np.sin(a)*q*squash[1],z))
        w=np.zeros((m*n,NB))
        for b,k in bones.items(): w[:,BI[b]]=k
        p=grid(R,w,slot)
        if ((normals(p.P,p.T)*(p.P-(c+ax*(h0+h1)/2))).sum(1)).mean()<0: p.T=p.T[:,::-1]
        return p
    def cuirass(s):
        def shape(p):
            P=p.P; fr=P[:,2]<-.02; P[:,2]-=np.where(fr,.016*bump(P[:,0],0,.035)*ss(1.05,1.16,P[:,1])+.014*bump(P[:,1],1.27,.09)*bump(P[:,0],0,.13),0); P[:,0]*=1-.05*bump(P[:,1],1.06,.05); P[:,2]*=1+.02
        b=s.body; k=np.minimum.reduce([s.neck(b.P,-.030),(.07-s.wa)*.12,b.P[:,1]-1.055]); p=s.shell(k,lambda p:.030+.004*ss(1.2,1.06,p.P[:,1]),46); shape(p); p.N=None; return p.lip(.024,None,.5)
    def faulds(s,n=30,lames=4):
        o=None; ys=np.linspace(1.075,.885,lames+1); a=np.arange(n)*2*np.pi/n
        for i in range(lames):
            y0,y1=ys[i]+.012,ys[i+1]-.010; f=.038+.0035*i; R=np.array([s.fall(y0,a,f-.004*(i>0)),s.fall((y0+y1)/2,a,f+.004),s.fall(y1,a,f+.005)]); q=grid(R,s.on_panels(R.reshape(-1,3)),0).lip(.009,None,.5,which=lambda m:m[:,1]<y1+.001); o=q if o is None else o+q
        return o
    def tassets(s):
        o=None
        for sx in(-1,1):
            R=[]; c=-np.pi/2+sx*.66
            for t in np.linspace(0,1,6):
                a=c+np.linspace(-1,1,7)*(.40-.05*t+.03*np.sin(t*3)); y=.912-.20*t; R.append(s.fall(y,a,.061+.004*np.sin(t*np.pi*5)+.002*t-.010*np.abs(np.linspace(-1,1,7))**3))
            R=np.array(R); p=grid(R,s.on_panels(R.reshape(-1,3)),0,closed=False)
            if ((normals(p.P,p.T)*(p.P*[1,0,1])).sum(1)).mean()<0: p.T=p.T[:,::-1]
            p=p.lip(.008); o=p if o is None else o+p
        return o
    def pauldrons(s,big=1.):
        o=None
        for m in 'lr':
            c=s.P0['upperarm_'+m]; d=s.P0['lowerarm_'+m]-c; d/=np.linalg.norm(d); sd=np.array([-1 if m=='l' else 1,0,0]); ax=-d*.35+np.array([0,.78,0])+sd*.55; ax/=np.linalg.norm(ax); b={'upperarm_'+m:.55,'clavicle_'+m:.45}
            p=s.as_body(s.ball(c+sd*.004+[0,-.006,0],ax,(.100*big,.095*big),.05,1.,b,18,6,(1.,1.12))).lip(.010); o=p if o is None else o+p
            for k in range(3):
                q=s.band(c,d,.078*big-.004*k,.084*big-.004*k,.020+.034*k,.066+.034*k,{'upperarm_'+m:1.},16,(1,1.06),bulge=.002).lip(.008); o=o+q
        return o
    def armplate(s):
        q=s.body; o=None
        for a,b,t in((.28,.86,.019),(1.16,1.97,.017)):
            p=q.cut(np.minimum((s.at-a)*.25,(b-s.at)*.25)); p.smooth(20); x=s.arm(p.P,p.W); p.swell(t+.006*ss(b-.25,b,x)*(a>1)+.003*ss(a+.12,a,x)); p=p.lip(.010); o=p if o is None else o+p
        for m in 'lr':
            c=s.P0['lowerarm_'+m]; u=c-s.P0['upperarm_'+m]; f=s.P0['hand_'+m]-c; u/=np.linalg.norm(u); f/=np.linalg.norm(f); out=u-f; out/=np.linalg.norm(out); w={'lowerarm_'+m:.5,'upperarm_'+m:.5}
            o=o+s.ball(c-out*.008,out,(.061,.060),-.25,.98,w,14,5,(1.,1.)).lip(.008); side=np.cross(u,f); side/=np.linalg.norm(side)
            fan=s.ball(c-out*.004-side*0,side*(1 if side@[1 if m=='r' else -1,0,0]>0 else -1),(.058,.052),.15,.98,w,12,4).lip(.006); o=o+fan
        return o
    def gauntlets(s):
        p=s.body.cut(np.minimum((s.at-1.93)*.25,1)); p.smooth(3).swell(.0045); o=p; P=p.P
        for m in 'lr':
            c=s.P0['hand_'+m]; f=c-s.P0['lowerarm_'+m]; f/=np.linalg.norm(f); o=o+s.band(c,-f,.040,.062,-.012,.105,{'lowerarm_'+m:.85,'hand_'+m:.15},16,(1,.9),m=4,bulge=-.004).lip(.008)
            g,a,d,n=s.r.grip(m); kn=c+d*.080-n*.012
            # a plate over the back of the hand
            x=np.linspace(-1,1,6); R=[]
            for t in np.linspace(0,1,4): R.append(c+np.outer(np.full(6,1),d)*(.012+.080*t)+np.outer(x*(.030+.012*t),a)-np.outer(.026-.008*x*x+.004*np.sin(t*9),n))
            q=grid(R,one(24,'hand_'+m),0,closed=False)
            if (normals(q.P,q.T)@(-n)).mean()<0: q.T=q.T[:,::-1]
            o=o+q.lip(.008)
        return o
    def legplate(s):
        b=s.body; o=None; y=b.P[:,1]; leg=s.legw>.35
        for a,c,t in((.595,.835,.024),(.115,.455,.018)):
            p=b.cut(np.where(leg,np.minimum(y-a,c-y),-1)); p.smooth(22); q=p.P[:,1]; p.swell(t+.004*ss(a+.05,a,q)+.003*ss(c-.05,c,q)); P=p.P; ax=s.leg_axis(P); P[:,2]-=.007*bump(P[:,0],ax[:,0],.012)*(P[:,2]<ax[:,1]); p.N=None; p=p.lip(.010); o=p if o is None else o+p
        for m,sx in(('l',-1),('r',1)):
            k=s.P0['calf_'+m]; f=np.array([0,.05,-1.]); w={'thigh_'+m:.5,'calf_'+m:.5}; o=o+s.ball(k+[0,.012,-.004],f,(.076,.080),-.05,.98,w,16,5,(1.,1.10)).lip(.008); o=o+s.ball(k+[sx*.030,.012,.004],np.array([sx,0,.05]),(.052,.056),.15,.98,w,12,4).lip(.006)
            for y0,y1,r0,r1 in((.606,.572,.079,.073),(.452,.486,.066,.071)): o=o+s.band(k*[1,0,1]+[0,0,.004],np.array([0,1.,0]),r0,r1,y0,y1,w,16,(1,1.08),m=2)
        # the shoe of lames
        p=b.cut(np.where(s.legw>.2,.135-y,-1)); P=p.P; p.smooth(34,.5,1-ss(.14,.07,P[:,1])*.98); p.smooth(4); p.swell(.015); P=p.P; f=P[:,1]<.055; P[f,1]=np.maximum(P[f,1]*.9,.003); P[:,1]+=.0035*np.sin(P[:,2]*150)*ss(.02,.05,P[:,1])*(P[:,2]<-.06); P[:,2]-=.022*ss(-.12,-.22,P[:,2]); p.N=None; p.slot[P[:,1]<.015]=7; return o+p
    def scales(s,row=.042,t=.026,low=1.030,hole=.40):
        """small plates laced in rows"""
        def shape(p): P=p.P; n=normals(P,p.T); f=((P[:,1]-low)/row)%1.; p.P=P+n*(.007*(1-f))[:,None]; p.shade*=.80+.24*ss(.0,.35,f)
        return s.trunk(t,low,hole,-.01,26,shape)
    # ---------------------------------------------------------------- what covers head and shoulders
    def drape(s,t,open_=(.066,.088),cy=1.612,low=1.36,neckr=.098,it=26,reach=.21,bib=.020):
        """hood or coif: over the skull, round the face, down on the shoulders"""
        b=s.body; P=b.P; x,y,z=P.T; face=np.where(z<-.045,(x/open_[0])**2+((y-cy)/open_[1])**2-1,9.); r=np.sqrt(x*x+(z*1.35)**2); k=np.minimum.reduce([face*.05,y-low-.05*np.abs(z)*0,np.where(y<1.50,reach-r,1.)]); k=np.where(s.wa>.6,-1,k); p=b.cut(k); P=p.P; e=(P[:,1]>1.56)&(P[:,1]<1.69)&(P[:,2]>-.085)&(P[:,2]<.02); P[e,0]=np.sign(P[e,0])*np.minimum(np.abs(P[e,0]),.0765); p.smooth(it,.5,None,.96); P=p.P
        q=bump(P[:,1],1.485,.062); c=np.array([0,-.030]); d=P[:,[0,2]]-c; L=np.linalg.norm(d,axis=1); want=np.maximum(L,neckr*(1+.5*ss(1.47,1.38,P[:,1]))); P[:,[0,2]]=c+d*((1-q)*1+q*want/np.maximum(L,1e-6))[:,None]; p.N=None; p.smooth(5,.5,None,.9); p.swell(t+bib*ss(1.49,1.43,p.P[:,1])); return p
    def hood(s):
        p=s.drape(.017,(.060,.090),1.612,1.345,.102,bib=.036); P=p.P; bk=ss(.0,.06,P[:,2])*ss(1.60,1.70,P[:,1]); P[:,2]+=.040*bk; P[:,1]+=.012*bk; p.N=None; return p.lip(.016,2,.5)
    def coif(s): return s.drape(.011,(.060,.080),1.612,1.390,.086,20,.17,bib=.003).lip(.010,None,.6)
    def scarf(s):
        p=s.body.cut(np.minimum.reduce([s.body.P[:,1]-1.40-.0*s.body.P[:,2],1.545-s.body.P[:,1],.155-np.abs(s.body.P[:,0])])); p.smooth(18); P=p.P; c=np.array([0,-.03]); d=P[:,[0,2]]-c; L=np.linalg.norm(d,axis=1); k=np.clip(.121/np.maximum(L,1e-6),1,2.0); P[:,[0,2]]=c+d*k[:,None]; p.N=None; p.swell(.010+.004*np.sin(P[:,1]*170+P[:,0]*25)); return p.lip(.012)
    def fur(s):
        """a pelt thrown over the shoulders"""
        b=s.body; x,y,z=b.P.T; k=np.minimum.reduce([s.neck(b.P,.012),np.where(s.wa>.3,(.42-s.at)*.25,1),y-1.285-.035*np.sin(np.abs(x)*40)]); p=b.cut(k); p.smooth(16); P=p.P; r=np.random.RandomState(3).rand(len(P)); p.swell(.040+.020*r); p.shade*=.78+.34*r; return p.lip(.020,None,.45)
    # ---------------------------------------------------------------- helmets, on the brow of a real head
    def steel(s,prof,n=40,c=(0,-.055),back=0.,m=1):
        """a turned shell: prof = [(height, half width, half depth, how far it leans back)], from the top"""
        a=np.arange(n)*2*np.pi/n; p=np.array(prof,float); t=np.arange(len(p)); from_=np.linspace(0,len(p)-1,(len(p)-1)*3*m+1)
        from scipy.interpolate import PchipInterpolator as I
        q=I(t,p,axis=0)(from_); R=[np.stack([np.cos(a)*w,np.full(n,y),c[1]+z+np.sin(a)*d],1) for y,w,d,z in q]; g=grid(R,one(len(R)*n,'head'),0)
        if ((normals(g.P,g.T)*(g.P-[0,1.6,-.055])).sum(1)).mean()<0: g.T=g.T[:,::-1]
        return g
    def rimmed(s,p,w=.007,deep=.008):
        """a raised border along the open edge"""
        e=p.edges(); e=np.unique(e[p.P[e].mean(1)[:,1]<1.755]); d,_=cKDTree(p.P[e]).query(p.P); q=p.cut(w*1.0-d); r=p.cut(d-w*.8); q.P=q.P+normals(q.P,q.T)*.0035; q.slot[:]=1; q.N=None; return r+q.lip(deep,None,.5)
    def helm(s,kind):
        DOME=[(1.7700,.002,.002,0),(1.7665,.030,.036,0),(1.7540,.058,.070,0),(1.7330,.078,.095,0),(1.7050,.0895,.110,0),(1.6700,.0940,.1165,0)]
        def x(p): return p.P.T
        if kind=='barbute':
            p=s.steel(DOME+[(1.6300,.0950,.1180,0),(1.5850,.0930,.1150,0),(1.5450,.0890,.1080,.002),(1.5050,.0950,.1080,.010)],48,m=2); X,Y,Z=x(p); fr=Z<-.075
            eye=np.maximum(np.abs(X)/.066,np.abs(Y-1.630)/.0215)-1; slot=np.maximum(np.abs(X)/(.018+.020*ss(1.60,1.50,Y)),(Y-1.632)/.02)-1; nose=np.maximum(np.abs(X)/.0065,np.abs(Y-1.636)/.030)-1; o=np.minimum(eye*.03,slot*.015); k=np.where(fr,o,1.); p=p.cut(k); p.P[:,2]-=.012*bump(p.P[:,0],0,.02)*(p.P[:,2]<-.1)*ss(1.76,1.66,p.P[:,1]); return s.rimmed(p.tidy())
        if kind=='sallet':
            p=s.steel(DOME+[(1.6450,.0965,.1200,.002),(1.6200,.1010,.1300,.012),(1.5950,.1090,.1480,.030),(1.5750,.1180,.1680,.050)],48,m=2); X,Y,Z=x(p); rim=1.652-.052*ss(-.12,-.055,Z)-.030*ss(-.03,.05,Z); p=p.cut(Y-rim); p.P[:,1]+=.004*bump(p.P[:,0],0,.012); return s.rimmed(p.tidy())
        if kind=='kettle':
            p=s.steel([(1.7760,.002,.002,0),(1.7710,.032,.038,0),(1.7570,.060,.072,0),(1.7330,.079,.096,0),(1.7020,.0890,.110,0),(1.6860,.0915,.1135,0)],40); b=s.steel([(1.6865,.0920,.1140,0),(1.6830,.1040,.1270,0),(1.6680,.1300,.1540,0),(1.6480,.1530,.1780,0),(1.6440,.1570,.1820,0)],40); band=s.steel([(1.6980,.0915,.1130,0),(1.6970,.0940,.1155,0),(1.6860,.0950,.1165,0)],40); band.slot[:]=1; return p+s.rimmed(b,.006,.006)+band
        if kind=='great':
            p=s.steel([(1.7760,.002,.002,0),(1.7740,.030,.036,0),(1.7600,.066,.080,0),(1.7300,.0900,.1100,0),(1.6800,.1000,.1230,0),(1.6300,.1030,.1290,0),(1.5700,.1010,.1270,0),(1.5150,.0960,.1180,0),(1.4900,.0980,.1150,0)],48,m=2); X,Y,Z=x(p); p.P[:,2]-=.022*bump(X,0,.040)*(Z<-.12)*ss(1.74,1.66,Y); p.N=None; p=s.rimmed(p)
            # the slits of the eyes and the breaths
            for sx in(-1,1):
                p=p+s.patch(p,[(sx*.012,1.640),(sx*.074,1.640),(sx*.074,1.6325),(sx*.012,1.6325)],7)
                for i in range(3):
                    for j in range(3): p=p+s.patch(p,[(sx*(.026+.014*i)+dx,1.590-.018*j+dy) for dx,dy in((-.003,.004),(.003,.004),(.003,-.004),(-.003,-.004))],7)
            c=s.patch(p,[(-.0045,1.745),(.0045,1.745),(.0045,1.500),(-.0045,1.500)],1,.004,7); d=s.patch(p,[(-.076,1.6515),(.076,1.6515),(.076,1.6440),(-.076,1.6440)],1,.004,9); return p+c+d
        if kind=='armet':
            p=s.steel(DOME+[(1.6300,.0950,.1170,0),(1.5850,.0920,.1120,0),(1.5450,.0830,.1000,0),(1.5150,.0800,.0920,0),(1.4900,.0960,.1080,0)],48,m=2); X,Y,Z=x(p); p.P[:,1]+=.010*bump(X,0,.010)*ss(-.13,-.06,Z)*ss(1.70,1.75,Y); p.N=None; p=s.rimmed(p)
            v=s.steel([(1.6650,.0975,.1215,0),(1.6400,.0985,.1260,0),(1.6050,.0975,.1330,0),(1.5700,.0930,.1240,0),(1.5400,.0870,.1070,0)],48,m=2); X,Y,Z=x(v); v=v.cut(-.055-Z-.25*np.abs(Y-1.60)); X,Y,Z=x(v); v.P[:,2]-=.034*bump(X,0,.030)*bump(Y,1.600,.040); v.N=None; v=s.rimmed(v,.004,.005); o=p+v
            for sx in(-1,1):
                o=o+s.patch(v,[(sx*.010,1.6440),(sx*.070,1.6410),(sx*.070,1.6355),(sx*.010,1.6375)],7); b=s.ball(np.array([sx*.0975,1.632,-.062]),np.array([sx,0,0.]),(.013,.007),0,.98,{'head':1.},10,3); b.slot[:]=1; o=o+b
                for i in range(4): o=o+s.patch(v,[(sx*(.018+.010*i)+dx,1.585-.004*i+dy) for dx,dy in((-.0022,.007),(.0022,.007),(.0022,-.007),(-.0022,-.007))],7)
            return o
        if kind=='morion':
            p=s.steel([(1.7850,.002,.002,0),(1.7790,.026,.040,0),(1.7600,.054,.074,0),(1.7330,.076,.099,0),(1.7000,.0880,.112,0),(1.6780,.0920,.1165,0)],40); c=s.tube([[0,1.690,-.176],[0,1.740,-.152],[0,1.787,-.108],[0,1.806,-.055],[0,1.787,-.002],[0,1.745,.040],[0,1.690,.066]],[.010,.022,.034,.038,.034,.022,.010],{'head':1.},10); c.P[:,0]*=.13; c.N=None
            a=np.arange(44)*2*np.pi/44; R=[]
            for t in np.linspace(0,1,5): up=.052*np.abs(np.sin(a))**3*t**1.5; R.append(np.stack([np.cos(a)*(.092+.044*t),1.679-.030*t+up*1.25,-.055+np.sin(a)*(.1165+.080*t)],1))
            b=grid(R,one(220,'head'),0); 
            if normals(b.P,b.T)[:,1].mean()<0: b.T=b.T[:,::-1]
            return p+c+s.rimmed(b,.006,.006)
        if kind=='conical':
            p=s.steel([(1.8450,.002,.002,0),(1.8200,.010,.012,0),(1.7850,.032,.040,0),(1.7450,.064,.079,0),(1.7050,.0850,.105,0),(1.6620,.0935,.1160,0)],40); band=s.steel([(1.6830,.0920,.1145,0),(1.6825,.0950,.1175,0),(1.6590,.0965,.1190,0)],40); band.slot[:]=1; n=s.patch(p,[(-.008,1.668),(.008,1.668),(.0075,1.612),(-.0075,1.612)],1,.004,4,-.181); return p.lip(.008)+band+n
    def patch(s,on,pts,slot,lift=.0022,n=3,z=None):
        """a small plate or a dark slit laid on the front of a shell"""
        q=np.array(pts,float); f=on.P[:,2]<-.055; t=cKDTree(on.P[f][:,:2]); d,i=t.query(np.zeros((1,2))); R=[]
        for v in np.linspace(0,1,n): R.append([q[0]*(1-v)+q[3]*v+(q[1]*(1-v)+q[2]*v-q[0]*(1-v)-q[3]*v)*u for u in np.linspace(0,1,n)])
        R=np.array(R); d,i=t.query(R.reshape(-1,2),k=4); w=1/(d+1e-4); w/=w.sum(1,keepdims=True); Z=(on.P[f][:,2][i]*w).sum(1); Z=np.minimum(Z,on.P[f][:,2][i].min(1)) if z is None else np.full(len(Z),z); P=np.concatenate([R.reshape(-1,2),(Z-lift)[:,None]],1); g=grid(P.reshape(n,n,3),one(n*n,'head'),slot,closed=False)
        if normals(g.P,g.T)[:,2].mean()>0: g.T=g.T[:,::-1]
        return g
    # ---------------------------------------------------------------- hair
    def scalp(s,t,line=0.,nape=1.545,it=3,rough=0.):
        """> 0 on the scalp: hairline over the brow, round the temples, behind the ears, to the nape"""
        b=s.body; x,y,z=b.P.T; ax=np.abs(x); front=1.6905+line-.20*np.maximum(0,ax-.035)+.0045*bump(ax,.047,.012)-.0025*np.cos(x*165)*ss(.05,.03,ax); side=1.632+(z+.075)*-.55; k=np.where(z<-.085,y-front,np.where(z<-.045,y-(front*(1-ss(-.085,-.045,z))+1.640*ss(-.085,-.045,z)),y-(1.628-(1.628-nape)*ss(-.022,.012,z)))); k=np.where((ax>.0745)&(z<.002)&(z>-.075)&(y<1.655),-1,k); k=np.where(y<1.5,-1,k); p=b.cut(k*1.); p.smooth(it); P=p.P; rim=np.unique(p.edges()); d,_=cKDTree(P[rim]).query(P)
        q=np.random.RandomState(5).rand(len(P)); lk=np.sin(P[:,0]*95+P[:,2]*30)*.0016; th=.0015+(t+lk+rough*q)*ss(-.004,.024,d)*(.75+.35*ss(1.66,1.73,P[:,1])); p.swell(th); p.shade*=.84+.12*q+500*lk*.12; return p
    def locks(s,drop,wide=.012,front=.0,bones='head',curl=0.,n=34,y0=1.705):
        """hair hanging round the back and the sides"""
        R=[];W=[];Fl=[]; a=np.linspace(-.30-front,np.pi+.30+front,n); rows=7
        for t in np.linspace(0,1,rows):
            y=y0-(drop+.045)*t; rx=.066+.030*np.sin(min(1,t*2.2)*np.pi*.5)+wide*t; rz=.072+.026*np.sin(min(1,t*2.2)*np.pi*.5); w=.006*np.sin(a*17)+.004*np.sin(a*29+1); q=1.-curl*ss(.7,1,t); x=np.cos(a)*(rx+w)*q; z=-.052+np.sin(a)*(rz+w)*(1-.10*t)*q; R.append(np.stack([x,y+.012*np.sin(a*11)*(t>.99),z],1)); b=np.zeros((n,NB)); k=ss(.45,1.,t)*(1 if drop>.17 else 0)*.65; b[:,BI['head']]=1-k; b[:,BI['spine_03']]=k; W.append(b); Fl.append(np.full(n,.22*t*t*(drop>.12)))
        p=grid(R,W,0,np.array(Fl),closed=False); 
        if ((normals(p.P,p.T)*(p.P-[0,1.6,-.05])).sum(1)).mean()<0: p.T=p.T[:,::-1]
        p.shade*=.9+.14*np.sin(np.tile(a,rows)*17); return p.lip(.012,None,.6)
    def tube(s,pts,rs,bones,n=8,flap=None,sq=1.):
        pts=np.asarray(pts,float); R=[]; m=len(pts)
        for i in range(m):
            d=pts[min(m-1,i+1)]-pts[max(0,i-1)]; d/=np.linalg.norm(d); x=np.cross(d,[0,0,1.]) if abs(d[2])<.9 else np.cross(d,[1.,0,0]); x/=np.linalg.norm(x); z=np.cross(x,d); a=np.arange(n)*2*np.pi/n; R.append(pts[i]+rs[i]*(np.outer(np.cos(a),x)+np.outer(np.sin(a)*sq,z)))
        W=np.zeros((m,n,NB))
        for i in range(m):
            for b,k in (bones[i] if isinstance(bones,list) else bones).items(): W[i,:,BI[b]]=k
        p=grid(R,W,0,None if flap is None else np.repeat(np.asarray(flap)[:,None],n,1)); c=np.repeat(pts,n,0)
        if ((normals(p.P,p.T)*(p.P-c)).sum(1)).mean()<0: p.T=p.T[:,::-1]
        return p
    def beard(s,kind):
        b=s.body; x,y,z=b.P.T; ax=np.abs(x)
        # the line of the cheek from the ear to the corner of the mouth, and under the jaw
        cheek=1.574+.55*np.maximum(0,z+.125); mouth=(ax/.034)**2+((y-1.5665)/.0125)**2-1; under=y-(1.507+.36*(z+.14)); k=np.minimum.reduce([cheek-y,mouth*.02,under,-.020-z]); k=np.where(y<1.47,-1,k)
        if kind==2: k=np.minimum(k,.021-ax)
        p=b.cut(k); p.smooth(2); P=p.P; q=np.random.RandomState(7).rand(len(P)); jaw=ss(1.585,1.535,P[:,1]); d={2:.010,3:.007,4:.017,5:.017}[kind]; p.swell(.002+d*jaw+.004*q*(kind>3)); P=p.P; ch=ss(1.552,1.515,P[:,1])*ss(-.09,-.14,P[:,2])*bump(P[:,0],0,.05)
        P[:,1]-={2:.016,3:.004,4:.026,5:.120}[kind]*ch; P[:,2]-={2:.004,3:.0,4:.006,5:.0}[kind]*ch
        if kind==5: P[:,0]*=1-.35*ch
        p.N=None; p.shade*=.84+.24*q; return p+s.moustache() if kind!=3 else p+s.moustache(.8)
    def moustache(s,k=1.):
        o=None
        for sx in(-1,1):
            p=s.tube([[0,1.5815,-.1655],[sx*.012,1.5800,-.1655],[sx*.024,1.5740,-.1575],[sx*.033,1.5650,-.1480]],[.0052*k,.0066*k,.0052*k,.0014],{'head':1.},6,sq=.8); o=p if o is None else o+p
        return o
    def on_cloak(s,P):
        W=np.zeros((len(P),NB)); y=P[:,1]; a=ss(1.40,1.30,y); b=ss(1.06,.86,y); W[:,BI['spine_03']]=1-a; W[:,BI['cloak_a']]=a*(1-b); W[:,BI['cloak_b']]=a*b; return W
    def on_tied(s,P):
        """a cape held down by the strap of the quiver: it goes with the back, and below the belt with the skirt"""
        W=np.zeros((len(P),NB)); y=P[:,1]; a=ss(1.27,1.05,y); lo=y<C.BELT; W[:,BI['spine_03']]=1-a; W[:,BI['pelvis']]=a; W[lo]=0; W[lo,BI['sk_bm']]=1; return W
    def cloak(s,y1=.42,half=.34,n=26,rows=10,tied=False):
        """from the shoulders down the back, in folds"""
        R=[];W=[];Fl=[]; u=np.linspace(-1,1,n)
        for t in np.linspace(0,1,rows):
            y=1.445-(1.445-y1)*t; h=.165+(half-.165)*t**.95; fo=.020*np.sin(u*13)*ss(.05,1,t)+.008*np.sin(u*27+1); sh=ss(.18,0,t); x=u*h*(1+.0*sh); z=.098+.135*ss(0,.45,t)+.05*t-u*u*(.115*sh+.10*(1-sh))+fo; yy=y-.050*(u*u)*sh; R.append(np.stack([x,yy,z],1)); W.append((s.on_tied if tied else s.on_cloak)(np.stack([x,yy,z],1))); Fl.append(np.full(n,(.30 if tied else .80)*t**1.4))
        S=np.zeros((rows,n),int); p=grid(R,W,S,np.array(Fl),closed=False)          # one colour to the hem: a border cut in two by its points would fray
        if normals(p.P,p.T)[:,2].mean()<0: p.T=p.T[:,::-1]
        c=s.body.cut(np.minimum.reduce([s.neck(s.body.P,-.008),s.body.P[:,1]-1.375+.25*np.maximum(0,s.body.P[:,2]),(.10-s.wa)*.12])); c=c.cut(np.where(c.P[:,2]<-.02,np.abs(c.P[:,0])-.045-.10*np.maximum(0,1.44-c.P[:,1]),1.)); c.smooth(14).swell(.045); return p.lip(.008,2,.6)+c.lip(.014)
    def belt(s,y=1.045,h=.040,t=.0): 
        a=np.arange(28)*2*np.pi/28; r=s.waist(a)+.016+t; R=[np.stack([np.cos(a)*(r+d),np.full(28,yy),np.sin(a)*(r+d)+.006],1) for yy,d in((y+h/2,0),(y-h/2,.003))]; p=grid(R,one(56,'pelvis'),0).lip(.010); f=.006-float(s.waist(-np.pi/2))-.020-t; bk=s.tube([[-.026,y+.022,f],[.026,y+.022,f],[.026,y-.022,f],[-.026,y-.022,f],[-.026,y+.022,f]],[.005]*5,{'pelvis':1.},5); bk.slot[:]=1; return p+bk
def build(sex='m',to=None):
    """the man, or the woman set on the man's bones (`to`), so one set of movements serves both"""
    import rig as R
    V,J,M=B.build(B.MALE if sex=='m' else B.FEMALE,height=1.74 if sex=='m' else 1.68); rg=R.Rig(V,J,M)
    if to is None: return Man(V,J,M,rg)
    d=to.r.pos-rg.pos; V=V+M@d; h=d[BI['head']]; J=dict(to.J)
    for k in('l-eye','r-eye'): J[k]=rg.J[k]+h
    return Man(V,J,M,to.r)
