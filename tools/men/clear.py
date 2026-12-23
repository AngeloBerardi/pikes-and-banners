"""Keeps things out of one another in every frame of every movement: the arms go round the trunk, the
shield is strapped along the forearm and stays off the legs and the face, the weapon passes beside the
body, skirts are carried by panels that the thighs push, cloaks hang behind, the scabbard beside.
The dressed man is a handful of tapered capsules (SHAPES), thick enough for armour."""
import numpy as np, body as B
from scipy.ndimage import gaussian_filter1d
BI=B.BI; UP=np.array([0,1.,0])
def unit(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
def rotv(w):
    """turns from rotation vectors (...,3)"""
    a=np.linalg.norm(w,axis=-1); k=w/np.maximum(a,1e-12)[...,None]; K=np.zeros(w.shape[:-1]+(3,3)); K[...,0,1]=-k[...,2];K[...,0,2]=k[...,1];K[...,1,0]=k[...,2];K[...,1,2]=-k[...,0];K[...,2,0]=-k[...,1];K[...,2,1]=k[...,0]; s=np.sin(a)[...,None,None]; c=(1-np.cos(a))[...,None,None]; return np.eye(3)+s*K+c*(K@K)
def arcs(a,b):
    a,b=unit(a),unit(b); v=np.cross(a,b); n=np.linalg.norm(v,axis=-1); an=np.arctan2(n,(a*b).sum(-1)); return rotv(v/np.maximum(n,1e-12)[...,None]*an[...,None])
def mv(R,v): return np.einsum('...ij,...j->...i',R,v)
def smooth(x,sig,loop): return gaussian_filter1d(x,sig,axis=0,mode='wrap' if loop else 'nearest')
# bone, from, to (at rest), thickness at both ends, how much wider than deep. `tag` tells what it is
def shapes(P):
    o=[]; mid=lambda a,b,t:P[a]*(1-t)+P[b]*t
    o+=[('hips','pelvis',(0,.80,-.028),(0,1.00,-.032),.200,.158,1.20),('belly','spine_01',(0,1.04,-.036),(0,1.15,-.034),.142,.142,1.24),('belly','spine_02',(0,1.16,-.034),(0,1.28,-.034),.146,.150,1.22),('chest','spine_03',(0,1.29,-.034),(0,1.39,-.022),.150,.118,1.30),('head','neck_01',(0,1.47,-.02),(0,1.54,-.03),.088,.088,1.),('head','head',(0,1.61,-.055),(0,1.68,-.050),.132,.130,.86)]
    for m in 'lr':
        x=1 if m=='r' else -1; T,K,A=P['thigh_'+m]+[-.018*x,-.03,-.022],P['calf_'+m]+[-.003*x,0,-.004],P['foot_'+m]+[.008*x,0,.004]; K2=P['calf_'+m]+[.007*x,0,.018]
        o+=[('thigh_'+m,'thigh_'+m,T,K,.108,.086,1.),('calf_'+m,'calf_'+m,K2,A,.088,.056,1.),('leg_'+m,'thigh_'+m,T*.86+K*.14,K,.100,.100,1.),('leg_'+m,'calf_'+m,K2,A,.092,.060,1.),('calf_'+m,'foot_'+m,P['foot_'+m]+[0,-.03,.03],P['ball_'+m]+[0,.02,-.05],.058,.045,1.)]
        o+=[('upper_'+m,'upperarm_'+m,P['upperarm_'+m],P['lowerarm_'+m],.098,.062,1.),('fore_'+m,'lowerarm_'+m,P['lowerarm_'+m],P['hand_'+m],.066,.046,1.)]
    return [(t,BI[b],np.asarray(a,float),np.asarray(c,float),ra,rb,sq) for t,b,a,c,ra,rb,sq in o]
class Clear:
    def __init__(s,rig):
        s.r=rig; s.P=rig.P; s.pos=rig.pos; s.sh=shapes(rig.P); s.g={m:rig.grip(m) for m in 'lr'}
    # ------------------------------------------------ how deep a point is in the dressed man
    def deep(s,D,p,X,skip=(),only=None,grow=0.):
        """X (F,n,3) -> depth (F,n) (negative = clear) and the way out (F,n,3)"""
        F,n=X.shape[:2]; best=np.full((F,n),-9.); N=np.zeros((F,n,3))
        for t,b,a,c,ra,rb,sq in s.sh:
            if t in skip or (only and t not in only) or (not only and t[:3]=='leg'): continue
            q=np.einsum('fji,fnj->fni',D[:,b],X-p[:,None,b])+s.pos[b]; k=np.array([1/sq,1,1.]); q=q*k; A=a*k; C=c*k; u=C-A; L=np.linalg.norm(u); u=u/L; h=np.clip((q-A)@u,0,L); e=q-A-h[...,None]*u; d=np.linalg.norm(e,axis=2); r=ra+(rb-ra)*h/L+grow; dep=r-d
            w=dep>best
            if w.any():
                nn=unit(e*k)                                    # way out, back in his own shape
                best=np.where(w,dep,best); N=np.where(w[...,None],np.einsum('fij,fnj->fni',D[:,b],nn),N)
        return best,N
    # ------------------------------------------------ an arm brought to where the hand must be
    def fist(s,D,p,m):
        g,a,d,n=s.g[m]; k=BI['hand_'+m]; H=D[:,k]; return mv(H,g-s.pos[k])+p[:,k],H@a,H@d,H@n
    def place(s,D,p,m,G,H,pole):
        u,l,h=(BI[x+m] for x in('upperarm_','lowerarm_','hand_')); P=s.pos; g=s.g[m][0]; lu=np.linalg.norm(P[l]-P[u]); lf=np.linalg.norm(P[h]-P[l]); S=p[:,u]; wr=G-mv(H,g-P[h]); d=wr-S; L=np.linalg.norm(d,axis=1); L2=np.clip(L,.09,lu+lf-.004); d=d/np.maximum(L,1e-6)[:,None]; wr=S+d*L2[:,None]
        e=pole-d*(pole*d).sum(1,keepdims=True); e=unit(e); ca=np.clip((lu*lu+L2*L2-lf*lf)/(2*lu*L2),-1,1); E=S+(d*ca[:,None]+e*np.sqrt(1-ca*ca)[:,None])*lu
        D[:,u]=arcs(mv(D[:,u],P[l]-P[u]),E-S)@D[:,u]; p[:,l]=E; D[:,l]=arcs(mv(D[:,l],P[h]-P[l]),wr-E)@D[:,l]; p[:,h]=wr; D[:,h]=H
    # ------------------------------------------------ arms, shield, weapon
    def strap(s,D,p,phi=0.,tilt=.17):
        """the shield along the left forearm: its back to the arm, its top up. phi turns it round the arm"""
        g,a,d,n=s.fist(D,p,'l'); el=unit(p[:,BI['lowerarm_l']]-g); f=-n*.55+np.array([-.42,0,-.42]); f=f-el*(f*el).sum(1,keepdims=True); f=unit(f); f=mv(rotv(el*np.broadcast_to(phi,(len(D),))[:,None]),f); f=unit(f+el*tilt)       # a little farther from the elbow
        up=UP-f*f[:,1:2]; k=np.linalg.norm(up,axis=1,keepdims=True); up=np.where(k>.12,up/np.maximum(k,1e-6),unit(np.cross(f,np.cross(np.array([0,0,-1.]),f)))); z=-f; R=np.stack([np.cross(up,z),up,z],2); return R,g+el*.155+f*.114,el
    def leg(s,D,p,m,at,pole,turn=0.):
        """a foot brought to `at` (the ankle), the knee toward `pole`"""
        t,c,f,b=(BI[x+m] for x in('thigh_','calf_','foot_','ball_')); P=s.pos; la=np.linalg.norm(P[c]-P[t]); lb=np.linalg.norm(P[f]-P[c]); S=p[:,t]; d=np.asarray(at,float)-S; L=np.linalg.norm(d,axis=1); L2=np.clip(L,.1,la+lb-.004); d=d/L[:,None]; e=np.asarray(pole,float)-d*(d@np.asarray(pole,float))[:,None]; e=unit(e); ca=np.clip((la*la+L2*L2-lb*lb)/(2*la*L2),-1,1); K=S+(d*ca[:,None]+e*np.sqrt(1-ca*ca)[:,None])*la; A=S+d*L2[:,None]
        D[:,t]=arcs(np.broadcast_to(P[c]-P[t],K.shape),K-S); p[:,c]=K; D[:,c]=arcs(np.broadcast_to(P[f]-P[c],K.shape),A-K); p[:,f]=A; D[:,f]=rotv(np.array([0,turn,0.])); D[:,b]=D[:,f]; p[:,b]=A+mv(D[:,f],P[b]-P[f])
    def run(s,D,p,loop,blade=None,far=None,shield=None,field=None,free='',steps=38,main='r'):
        """D, p are changed in place. blade: points of the weapon in its own space (grip at 0, +Y the point) and its
        way in the fist (F,3,3); far: where the left hand holds the shaft; shield: outline points; free: hands left alone"""
        F=len(D); out={}; st={}; o='l' if main=='r' else 'r'
        for m in 'lr':
            G,_,_,_=s.fist(D,p,m); k=BI['hand_'+m]; st[m]=[G.copy(),D[:,k].copy(),unit(p[:,BI['lowerarm_'+m]]-p[:,BI['upperarm_'+m]])*.25]
        if shield is not None and 'l' not in free: up=st['l'][0][:,1]-p[:,BI['spine_03'],1]; st['l'][0][:,1]-=.10*ss(-.22,.02,up)           # the rim below the eyes
        G0={m:st[m][0].copy() for m in 'lr'}; H0={m:st[m][1].copy() for m in 'lr'}; phi=np.zeros(F); W=None
        if blade is not None:
            pts,Rw=blade; loc=np.einsum('fji,fjk->fik',H0[main],Rw)        # the weapon in the space of the hand
        def arm(m,k):
            G,H,E=st[m]; s.place(D,p,m,G,H,E); a=p[:,BI['lowerarm_'+m]]; b=p[:,BI['hand_'+m]]; g=s.fist(D,p,m)[0]
            t=np.array([0.,.3,.65,1.,1.3]); X=np.stack([a,a*.7+b*.3,a*.35+b*.65,b,g],1); r=np.array([.050,.050,.044,.040,.050])
            d,n=s.deep(D,p,X,skip=('upper_l','fore_l','upper_r','fore_r')); d=np.maximum(d+r,0)
            if field is not None: d2,n2=field(X,r); w=d2>d; d=np.where(w,d2,d); n=np.where(w[...,None],n2,n)
            c=n*d[...,None]; w=np.array([.0,.25,.6,.9,1.]); i=(d*w).argmax(1); G+=.55*c[np.arange(F),i]*w[i][:,None]; w=np.array([1.,.7,.3,0,0]); i=(d*w).argmax(1); E+=2.2*c[np.arange(F),i]*w[i][:,None]*.25/.25
            return c
        for k in range(steps):
            for m in 'lr':
                if m not in free: arm(m,k)
            if shield is not None:
                R,T,el=s.strap(D,p,phi); X=T[:,None]+np.einsum('fij,nj->fni',R,shield); d,n=s.deep(D,p,X,skip=('upper_l','fore_l')); d=np.maximum(d+.012,0)
                if field is not None: d2,n2=field(X,.01); w=d2>d; d=np.where(w,d2,d); n=np.where(w[...,None],n2,n)
                i=d.argmax(1); q=np.arange(F); c=n[q,i]*d[q,i][:,None]; rr=X[q,i]-T; phi+=.5*(np.cross(rr,c)*el).sum(1)/np.maximum((rr*rr).sum(1),.03); st['l'][0]+=.40*c; st['l'][2]+=.3*c
            if blade is not None:
                G,H,_=st[main]
                if far is not None and o not in free and k: G=G+.6*(st[o][0]-held)-.5*(st[o][0]-s.fist(D,p,o)[0])       # the shaft follows what the other hand gives way, and comes to it where it cannot reach
                Rn=np.einsum('fij,fjk->fik',H,loc); X=G[:,None]+np.einsum('fij,nj->fni',Rn,pts); sk=('upper_'+main,'fore_'+main)+(('upper_'+o,'fore_'+o) if far is not None else ()); d,n=s.deep(D,p,X,skip=sk)
                if field is not None: d6,n6=s.deep(D,p,X,only=('hips',),grow=.065); w=d6>d; d=np.where(w,d6,d); n=np.where(w[...,None],n6,n)           # in the saddle the skirts stand out
                d=np.maximum(d+.018,0)
                if far is not None:
                    # his own arms may lie along the shaft but not across it far from the hands
                    d3,n3=s.deep(D,p,X,only=('upper_l','upper_r')); d3=np.maximum(d3-.015,0)*(np.abs(pts[:,1])>.12); w=d3>d; d=np.where(w,d3,d); n=np.where(w[...,None],n3,n)
                if field is not None: d2,n2=field(X,.02); w=d2>d; d=np.where(w,d2,d); n=np.where(w[...,None],n2,n)
                if shield is not None:
                    q=np.einsum('fji,fnj->fni',R,X-T[:,None]); inn=(np.abs(q[...,0])<.27)&(np.abs(q[...,1])<.36); dz=.075-np.abs(q[...,2]-.02); d4=np.where(inn,np.maximum(dz,0),0); sg=np.sign(q[...,2]-.02+1e-6)
                    # it stays on the side of the shield where its hand is
                    hq=np.einsum('fji,fj->fi',R,G-T)[:,2]; sg=np.sign(hq)[:,None]*np.ones_like(sg); d4=np.where(inn,np.maximum(.06-sg*(q[...,2]-.01),0),0); d4=np.where(d4>.45,0,d4); w=d4>d; d=np.where(w,d4,d); n=np.where(w[...,None],np.einsum('fi,fn->fni',R[:,:,2],sg),n)
                # nor does it run along his own forearm: the elbow goes off its line
                f_=unit(p[:,BI['lowerarm_'+main]]-G); Y=Rn[:,:,1]; cc=(f_*Y).sum(1); st[main][2]=st[main][2]+unit(f_-Y*cc[:,None])*(.16*ss(.72,.95,np.abs(cc)))[:,None]
                qf=np.arange(F)
                for side in(pts[:,1]>=0,pts[:,1]<0):
                    if not side.any(): continue
                    dd=np.where(side,d,0); i=dd.argmax(1); c=n[qf,i]*dd[qf,i][:,None]; rr=X[qf,i]-G; L=np.maximum((rr*rr).sum(1),1e-4); lever=ss(.10,.30,np.sqrt(L)); w=np.cross(rr,c)/np.maximum(L,.04)[:,None]*(.62*lever)[:,None]; H=np.einsum('fij,fjk->fik',rotv(w),H); G=G+c*(.62*(1-.65*lever))[:,None]
                st[main][0]=G; st[main][1]=H; Rn=np.einsum('fij,fjk->fik',H,loc)
                if far is not None and 'l' not in free:
                    y=Rn[:,:,1]; st['l'][0]=G+y*far; held=st['l'][0].copy(); a=np.einsum('fij,j->fi',st['l'][1],s.g['l'][1]); sg=np.sign((a*y).sum(1))[:,None]; st['l'][1]=np.einsum('fij,fjk->fik',arcs(a,y*sg),st['l'][1])
            if k in(8,18,27,36):
                # no jerks: what he gives way is spread over the frames before and after
                sig={8:1.8,18:1.4,27:1.2,36:1.1}[k]
                for m in 'lr':
                    if m in free: continue
                    st[m][0]=G0[m]+smooth(st[m][0]-G0[m],sig,loop); st[m][2]=smooth(st[m][2],sig,loop); Q=np.einsum('fij,fkj->fik',st[m][1],H0[m]); from scipy.spatial.transform import Rotation as Ro
                    rv=smooth(Ro.from_matrix(Q).as_rotvec(),sig,loop); st[m][1]=np.einsum('fij,fjk->fik',rotv(rv),H0[m])
                phi=smooth(phi,sig,loop)
                if far is not None and o not in free: held=st[o][0].copy()
        for m in 'lr':
            if m not in free: s.place(D,p,m,*st[m])
        if shield is not None: R,T,_=s.strap(D,p,phi); out['shield']=(R,T)
        if blade is not None: out['blade']=np.einsum('fij,fjk->fik',D[:,BI['hand_'+main]],loc)
        return out
# ---------------------------------------------------------------- cloth that hangs: skirts and cloaks
# a skirt is eight panels hinged at the belt, each swinging out its own way; a point follows the two nearest
PANELS=[('sk_fm',(0.,-1.),(0.,-.150)),('sk_fl',(-.26,-.966),(-.100,-.140)),('sk_sl',(-1.,0.),(-.180,.0)),('sk_bl',(-.26,.966),(-.100,.140)),('sk_bm',(0.,1.),(0.,.150)),('sk_br',(.26,.966),(.100,.140)),('sk_sr',(1.,0.),(.180,.0)),('sk_fr',(.26,-.966),(.100,-.140))]
BELT=1.02
HINGES=np.array([(x,BELT,z) for _,_,(x,z) in PANELS]+[(0,1.40,.095),(0,.96,.17),(-.215,1.035,-.045)])       # panels, cloak (above, below), scabbard
WAY=np.array([(a,0,b) for _,(a,b),_ in PANELS]); TANG=np.cross(UP,WAY)*-1.           # turning round TANG by +t lifts the panel outward
PANG=np.arctan2([z for _,_,(x,z) in PANELS],[x for _,_,(x,z) in PANELS])
def panel_weights(x,z):
    """(n,8): how much each panel carries a point of the skirt that stands at x, z when at rest"""
    a=np.arctan2(z,x); o=np.zeros((len(a),8)); n=np.argsort(PANG); g=PANG[n]; k=np.searchsorted(g,a,'right')-1; lo=n[k%8]; hi=n[(k+1)%8]; w=((a-g[k%8])%(2*np.pi))/((g[(k+1)%8]-g[k%8])%(2*np.pi)); w=w*w*(3-2*w); i=np.arange(len(a)); o[i,lo]=1-w; o[i,hi]=w; return o
# the horse under a rider, as he stands; every mount is about as wide where the legs go
HORSE=[((0,1.02,-.55),(0,1.02,.70),.335,.345),((0,1.27,-.50),(0,1.27,.72),.285,.300),((0,1.38,-.66),(0,1.93,-1.08),.19,.13),((0,1.97,-1.12),(0,1.72,-1.50),.12,.09),((0,1.60,-.27),(0,1.62,-.30),.075,.075),((-.07,1.57,.30),(.07,1.57,.30),.115,.115)]
def on_horse(X,grow=0.):
    X=np.asarray(X,float); best=np.full(X.shape[:-1],-9.); N=np.zeros_like(X); g=np.broadcast_to(np.asarray(grow,float),X.shape[-2:-1])
    for a,b,ra,rb in HORSE:
        a,b=np.array(a,float),np.array(b,float); u=b-a; L=np.linalg.norm(u); u/=L; h=np.clip((X-a)@u,0,L); e=X-a-h[...,None]*u; d=np.linalg.norm(e,axis=-1); dep=ra+(rb-ra)*h/L-d; w=dep>best; best=np.where(w,dep,best); N=np.where(w[...,None],unit(e),N)
    return np.maximum(best+g,0),N
class Hang:
    """cloth: sk = (rest points, weights on the panels) of a skirt; ck = (rest points, share of the lower half) of a cloak"""
    def __init__(s,cl,sk,ck,sheath): s.c=cl; s.sk=sk; s.ck=ck; s.sheath=sheath; s.pos=cl.pos
    def skirt(s,D,p,loop,horse=False,floor=False):
        # who lies down has the ground under his skirts: there they only fall over his legs
        F=len(D); P,W=s.sk; b=BI['pelvis']; R=D[:,b]; o=p[:,b]; hz=HINGES[:8]
        gl=-np.einsum('fji,j->fi',R,UP); out=np.einsum('fi,ki->fk',gl,WAY); dn=-gl[:,1:2]; grav=np.degrees(np.arctan2(out,np.maximum(dn,.05))); flare=np.array([9.,9.,11.,9.,9.,9.,11.,9.]); lo=-14.; hi=80. if floor else 92.; th0=np.clip(grav*(.35 if floor else .75)-flare*.55,lo,30. if floor else 60.); th=th0.copy(); act=W>1e-3
        def at(th):
            Q=rotv(TANG[None]*np.radians(th)[...,None]); X=np.zeros((F,len(P),3)); parts=[]
            for k in range(8):
                r=np.einsum('fij,nj->fni',Q[:,k],P-hz[k]); parts.append(r); X+=W[None,:,k,None]*(r+hz[k])
            return X,parts
        # near the belt a panel cannot give way, and need not: the thigh hardly moves there
        lev=ss(.09,.20,BELT-P[:,1]); f3=lambda x:np.maximum(x,np.maximum(np.roll(x,1,0) if loop else np.r_[x[:1],x[:-1]],np.roll(x,-1,0) if loop else np.r_[x[1:],x[-1:]])); last=46
        for it in range(last):
            X,r=at(th); w=np.einsum('fij,fnj->fni',R,X-s.pos[b])+o[:,None]; d,n=s.c.deep(D,p,w,only=('leg_l','leg_r'),grow=.004); d=np.maximum(d,0)*lev
            d5,n5=s.c.deep(D,p,w,only=('hips',),grow=-.050); d5=np.maximum(d5,0)*lev; k=d5>d; d=np.where(k,d5,d); n=np.where(k[...,None],n5,n)
            if horse: d2,n2=on_horse(w,.012); d2=d2*lev; k=d2>d; d=np.where(k,d2,d); n=np.where(k[...,None],n2,n)
            nl=np.einsum('fji,fnj->fni',R,n); g=np.stack([np.einsum('fnj,fnj->fn',np.cross(TANG[k],r[k]),nl)*W[None,:,k] for k in range(8)],2); q=d/np.maximum((g*g).sum(2),1.2e-2)
            step=np.degrees(q[...,None]*np.maximum(g,0)).max(1)
            # its weight brings it down, the leg pushes it up
            fall=.16*(th-th0) if it<30 else 0.; th=np.clip(th+np.minimum(step,12.)*.8-fall*(step<.3),lo,hi)
            if it in(16,30): th=np.maximum(smooth(f3(th),1.0,loop),th0)
        th=smooth(th,.8,loop); Q=rotv(TANG[None]*np.radians(th)[...,None]); s.left=float(np.percentile(d,99.9))
        Rw=np.einsum('fij,fkjl->fkil',R,Q); T=np.einsum('fij,kj->fki',R,hz-s.pos[b])+o[:,None]; return [(Rw[:,k],T[:,k]) for k in range(8)]
    def cloak(s,D,p,loop,horse=False,floor=False,sheath=None):
        """two lengths of cloth, one hinged at the shoulders, the other to the first at the height of the belt"""
        F=len(D); P,low=s.ck; b=BI['spine_03']; R=D[:,b]; o=p[:,b]; ha,hb=HINGES[8],HINGES[9]; X0=np.array([1.,0,0])
        gl=-np.einsum('fji,j->fi',R,UP); g=np.degrees(np.arctan2(gl[:,2],np.maximum(-gl[:,1],.05))); A=np.clip(g*(.3 if floor else .85),-12,30 if floor else 75); B_=np.zeros(F); A0=A.copy()
        for it in range(0 if floor else 30):
            Qa=rotv(X0[None]*-np.radians(A)[:,None]); Qb=np.einsum('fij,fjk->fik',Qa,rotv(X0[None]*-np.radians(B_)[:,None])); ra=np.einsum('fij,nj->fni',Qa,P-ha); mb=np.einsum('fij,j->fi',Qa,hb-ha); rb=np.einsum('fij,nj->fni',Qb,P-hb)+mb[:,None]; r=ra*(1-low[None,:,None])+rb*low[None,:,None]; X=r+ha; w=np.einsum('fij,fnj->fni',R,X-s.pos[b])+o[:,None]
            d,n=s.c.deep(D,p,w,skip=('head','fore_l','fore_r'),grow=.012); d=np.maximum(d,0)
            if horse: d2,n2=on_horse(w,.02); k=d2>d; d=np.where(k,d2,d); n=np.where(k[...,None],n2,n)
            if d.max()<.003: break
            nl=np.einsum('fji,fnj->fni',R,n); ga=np.einsum('fnj,fnj->fn',np.cross(-X0,r),nl); gb=np.einsum('fnj,fnj->fn',np.cross(-X0,rb-mb[:,None]),nl)*low; q=d/np.maximum(ga*ga+gb*gb,6e-3); A=A+np.minimum(np.degrees((q*np.maximum(ga,0)).max(1)),10)*.55; B_=B_+np.minimum(np.degrees((q*np.maximum(gb,0)).max(1)),14)*.55
            # below, it falls back toward the ground
            if it<20: B_=B_-.10*np.clip(A+B_-np.maximum(g,0)*.9,0,40)
            A=np.clip(A,-12,110); B_=np.clip(B_,-70,100)
            if it in(10,18,24): A=np.maximum(smooth(A,1.4,loop),A0); B_=smooth(B_,1.4,loop)
        A=smooth(A,1.,loop); B_=smooth(B_,1.,loop); Qa=rotv(X0[None]*-np.radians(A)[:,None]); Qb=np.einsum('fij,fjk->fik',Qa,rotv(X0[None]*-np.radians(B_)[:,None])); mb=np.einsum('fij,j->fi',Qa,hb-ha)
        return [(np.einsum('fij,fjk->fik',R,Qa),mv(R,ha-s.pos[b])+o),(np.einsum('fij,fjk->fik',R,Qb),mv(R,mb+ha-s.pos[b])+o)]
    def side(s,D,p,loop,horse=False,floor=False):
        """the scabbard: swings from the belt, off the leg"""
        F=len(D); b=BI['pelvis']; R=D[:,b]; o=p[:,b]; h=HINGES[10]; P=s.sheath; gl=-np.einsum('fji,j->fi',R,UP); w=np.stack([np.arctan2(gl[:,2],np.maximum(-gl[:,1],.1))*-.6,0*gl[:,0],np.arctan2(-gl[:,0],np.maximum(-gl[:,1],.1))*-.3],1); w=np.clip(w,-.8,.8)
        for it in range(30):
            Q=rotv(w); r=np.einsum('fij,nj->fni',Q,P-h); X=np.einsum('fij,fnj->fni',R,r+h-s.pos[b])+o[:,None]; d,n=s.c.deep(D,p,X,only=('thigh_l','calf_l','hips','thigh_r','calf_r'),grow=.045); d=np.maximum(d,0)
            if horse: d2,n2=on_horse(X,.03); k=d2>d; d=np.where(k,d2,d); n=np.where(k[...,None],n2,n)
            if d.max()<.002: break
            nl=np.einsum('fji,fnj->fni',R,n); f=np.arange(F); i=(d*np.linalg.norm(P-h,axis=1)).argmax(1); rr=r[f,i]; c=nl[f,i]*d[f,i][:,None]; dw=np.cross(rr,c)/np.maximum((rr*rr).sum(1),.02)[:,None]; w=w+.7*dw
            if it in(8,16): w=smooth(w,1.3,loop)
        w=smooth(w,.8,loop); Q=rotv(w); return [(np.einsum('fij,fjk->fik',R,Q),mv(R,h-s.pos[b])+o)]
    def all(s,D,p,loop,horse=False,floor=False): return s.skirt(D,p,loop,horse,floor)+s.cloak(D,p,loop,horse,floor)+s.side(D,p,loop,horse,floor)
