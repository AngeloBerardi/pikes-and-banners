"""Keeps things out of one another in every frame of every movement: the arms go round the trunk, the
shield is strapped along the forearm and stays off the legs and the face, the weapon passes beside the
body, skirts are carried by panels that the thighs push, cloaks hang behind, the scabbard beside.
How much room everything takes is measured on the real soldiers (envelope.py), kind by kind of weapon."""
import numpy as np, anatomy as An, body as B, envelope as V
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
TRUNK=('hips','belly','waist','chest','neck','head','clav_l','clav_r'); LEGS=('thigh_l','calf_l','foot_l','thigh_r','calf_r','foot_r')
def nearest(X,S,N,far=.09,deep_=.26):
    """X (F,n,3) against a surface given as points with their outward way, (F,m,3) each: depth and way out"""
    F,n=X.shape[:2]; x=X.astype(np.float32); s_=S.astype(np.float32); d=((x**2).sum(2)[:,:,None]+(s_**2).sum(2)[:,None]-2*x@s_.transpose(0,2,1)); i=d.argmin(2); f=np.arange(F)[:,None]; q=S[f,i]; m=N[f,i]; e=X-q; h=(e*m).sum(2); lat=np.linalg.norm(e-m*h[...,None],axis=2); return np.where((lat<far)&(h>-deep_),-h,-9.),m
class Clear:
    def __init__(s,rig):
        s.arms={m:An.Arm(rig.pos,rig.grip(m),m) for m in 'lr'}
        s.r=rig; s.P=rig.P; s.pos=rig.pos; s.g={m:rig.grip(m) for m in 'lr'}; s.E=V.load(); s.kit='sword'; s._m={}
        J=np.asarray(rig.pos); fist={m:s.g[m][0] for m in 'lr'}; s.fr={k:V.frame(J,k,fist) for k in V.LIMBS}; s.bone={k:v[1] for k,v in V.LIMBS.items()}
        from scipy.spatial import cKDTree
        # only what faces outward: the lining of a blanket or the inner side of a stirrup would draw things into the beast
        h=s.E['horse']; hn=unit(h[:,3:]); ok=(np.abs(h[:,0])<.10)|(hn[:,0]*np.sign(h[:,0])>-.15); s.hp,s.hn=h[ok,:3],hn[ok]; s.tree=cKDTree(s.hp)
    def get(s,k):
        """a measure of whoever moves so; peasants, who are not among the soldiers, are dressed as javelin men"""
        q=s.kit+'/'+k; return s.E.get(q,s.E.get('throw/'+k)) if s.kit=='plain' else s.E.get(q)
    def limb(s,k):
        q=(s.kit,k)
        if q not in s._m: e=s.get(k); s._m[q]=None if e is None else (e[0],e[1],e[2:].reshape(V.NT,V.NA))
        return s._m[q]
    # ------------------------------------------------ how deep a point is in the dressed man
    def deep(s,D,p,X,only=TRUNK+LEGS,grow=0.):
        """X (F,n,3) -> depth (F,n) (negative = clear) and the way out (F,n,3)"""
        F,n=X.shape[:2]; best=np.full((F,n),-9.); N=np.zeros((F,n,3))
        for k in only:
            m=s.limb(k)
            if m is None: continue
            t0,t1,R=m; o,u,e1,e2=s.fr[k]; b=s.bone[k]; q=np.einsum('fji,fnj->fni',D[:,b],X-p[:,None,b])+s.pos[b]-o; h=(q@u-t0)/(t1-t0)*V.NT-.5; x,y=q@e1,q@e2; r=np.hypot(x,y); a=(np.arctan2(y,x)/(2*np.pi)*V.NA)%V.NA
            i0=np.clip(np.floor(h).astype(int),0,V.NT-1); i1=np.minimum(i0+1,V.NT-1); w=np.clip(h-i0,0,1); j0=a.astype(int)%V.NA; j1=(j0+1)%V.NA; v=a-np.floor(a); rr=(R[i0,j0]*(1-v)+R[i0,j1]*v)*(1-w)+(R[i1,j0]*(1-v)+R[i1,j1]*v)*w
            out=np.maximum(np.maximum(-.5-h,h-V.NT+.5),0)/V.NT*(t1-t0); dep=np.where(out>.015,-9.,rr+grow-r); g=dep>best
            if g.any():
                rm=np.maximum(r,1e-6); nn=(x/rm)[...,None]*e1+(y/rm)[...,None]*e2; best=np.where(g,dep,best); N=np.where(g[...,None],np.einsum('fij,fnj->fni',D[:,b],nn),N)
        return best,N
    def skin(s,D,p,k,ts,na=8,grow=0.):
        """points on the outside of a limb, at the shares `ts` of its length from joint to joint: (F,n,3), share of each"""
        t0,t1,R=s.limb(k); o,u,e1,e2=s.fr[k]; b=s.bone[k]; _,a,c=V.LIMBS[k]; L=np.linalg.norm((s.g[c][0] if isinstance(c,str) else s.pos[c])-s.pos[a]) if c is not None else 1.; X=[];T=[]
        for t in ts:
            h=t*L; i=int(np.clip((h-t0)/(t1-t0)*V.NT,0,V.NT-1))
            for j in range(na): q=j*V.NA/na; g=q/V.NA*2*np.pi; r=R[i,int(q)]+grow; X.append(o+u*h+(e1*np.cos(g)+e2*np.sin(g))*r); T.append(t)
        return np.einsum('fij,nj->fni',D[:,b],np.array(X)-s.pos[b])+p[:,None,b],np.array(T)
    def horse(s,X,grow=0.):
        d,i=s.tree.query(X.reshape(-1,3),distance_upper_bound=.35); ok=np.isfinite(d); i=np.where(ok,i,0); e=X.reshape(-1,3)-s.hp[i]; n=s.hn[i]; h=(e*n).sum(1); return np.where(ok&(h>-.25)&(np.linalg.norm(e-n*h[:,None],axis=1)<.06),grow-h,-9.).reshape(X.shape[:-1]),n.reshape(X.shape)
    # ------------------------------------------------ an arm brought to where the hand must be
    def fist(s,D,p,m):
        g,a,d,n=s.g[m]; k=BI['hand_'+m]; H=D[:,k]; return mv(H,g-s.pos[k])+p[:,k],H@a,H@d,H@n
    def place(s,D,p,m,G,H,pole):
        """the arm as a real one goes there: the elbow folds as a hinge, the forearm turns with the hand"""
        a=s.arms[m]; S=p[:,a.u]; W=G-mv(H,a.g0); d=W-S; L=np.linalg.norm(d,axis=1); W=S+d*(np.clip(L,.09,a.lu+a.lf-.004)/np.maximum(L,1e-6))[:,None]
        E,Du,Df,_,_,_,_=a.solve(S,W,pole,H); D[:,a.u]=Du; p[:,a.l]=E; D[:,a.l]=Df; p[:,a.h]=W; D[:,a.h]=H
    def true(s,D,p,m):
        """the same arm, just where it is, with its bones turned as they must be"""
        a=s.arms[m]; S=p[:,a.u]; W=p[:,a.h]; d=An.unit(W-S); e=p[:,a.l]-S; e=e-d*(e*d).sum(1,keepdims=True); far=np.linalg.norm(e,axis=1)>.02; hu=mv(D[:,a.u],a.h0); e=np.where(far[:,None],e,np.cross(d,hu)); _,Du,Df,_,_,_,_=a.solve(S,W,e,D[:,a.h]); D[:,a.u]=Du; D[:,a.l]=Df
    def posture(s,D,p,m,G,H,E,loop,roll,flip=False,edged=False):
        """the easiest way of holding the hand there: where the elbow goes (all round the line from the shoulder to the
        wrist) and how the fist turns round what it holds (roll: 0 not at all .. 1 as it likes; flip: also the other
        way up), the best path through the whole movement"""
        a=s.arms[m]; F=len(G); T=D[:,a.c]; S=p[:,a.u]; NS=24; rs=np.zeros(1) if roll<=0 else np.linspace(-np.pi,np.pi,24,endpoint=False); NR=len(rs); best=None; body=tuple(x for x in TRUNK if x!='clav_'+m)
        for fl in((0,1) if flip else (0,)):
            H1=np.einsum('fij,fjk->fik',rotv(mv(H,a.d0)*np.pi),H) if fl else H; C=np.zeros((F,NR,NS)); ax=mv(H1,a.a0); sw=np.arange(NS)*2*np.pi/NS; keep=[]
            for i,r in enumerate(rs):
                Hr=np.einsum('fij,fjk->fik',An.about(ax,np.full(F,r)),H1); W=G-mv(Hr,a.g0); d=unit(W-S); e0=unit(E-d*(E*d).sum(1,keepdims=True)); X=[]
                for k,q in enumerate(sw):
                    e=mv(An.about(d,np.full(F,q)),e0); C[:,i,k]=a.strain(S,W,e,Hr,T)+.10*(1-np.cos(q))*2; El=a.solve(S,W,e,Hr)[0]; X+=[El,El*.55+W*.45]
                X=np.stack(X,1); dd,_=s.deep(D,p,X,body); dd=np.maximum(dd+.02,0).reshape(F,NS,2).max(2); C[:,i]+=(dd/.035)**2+(.25*(np.degrees(r)/30)**2 if 0<roll<1 else (.45 if edged else .06)*(1-np.cos(r)))
            C=np.minimum(C,300)+(.15 if fl else 0)
            # the way through time, never a leap (a loop is gone round twice)
            js=np.minimum(np.abs(np.arange(NS)[:,None]-np.arange(NS)[None]),NS-np.abs(np.arange(NS)[:,None]-np.arange(NS)[None]))*360/NS; dr=np.abs(np.degrees(rs)[:,None]-np.degrees(rs)[None]); dr=np.minimum(dr,360-dr); cs=(js/16.)**2; cr=(dr/14.)**2; N=F*(2 if loop else 1); V=C[0].copy(); bk=[]
            for f in range(1,N):
                A=V[:,:,None]+cs[None]; ks=A.argmin(1); V1=A.min(1); A=V1[:,None,:]+cr[:,:,None]; kr=A.argmin(0); V=A.min(0)+C[f%F]; bk.append((ks,kr))
            r,k=np.unravel_index(V.argmin(),V.shape); way=[(r,k)]
            for ks,kr in bk[::-1]: r=kr[r,k]; k=ks[r,k]; way.append((r,k))
            way=np.array(way[::-1])[-F:] if not loop else np.array(way[::-1])[F//2:F//2+F]; way=np.roll(way,F//2,0) if loop else way; tot=C[np.arange(F),way[:,0],way[:,1]].mean()
            if best is None or tot<best[0]: best=(tot,H1,ax,rs[way[:,0]],sw[way[:,1]])
        _,H1,ax,ra,sa=best; un=lambda x:np.unwrap(np.r_[x,x[:1]])[:F] if loop else np.unwrap(x)
        def soft(x):
            x=un(x)
            if not loop: return smooth(x,1.2,False)
            turn=np.round((x[-1]-x[0])/(2*np.pi))*2*np.pi; lin=turn*np.arange(F)/F; return smooth(x-lin,1.2,True)+lin
        ra=soft(ra); sa=soft(sa); Hr=np.einsum('fij,fjk->fik',An.about(ax,ra),H1); W=G-mv(Hr,a.g0); d=unit(W-S); e0=unit(E-d*(E*d).sum(1,keepdims=True)); return Hr,mv(An.about(d,sa),e0)*.25
    def wrists(s,D,p,m,H,part,lim=1.):
        """the hand brought back to where a wrist can go"""
        a=s.arms[m]; F=unit(p[:,a.h]-p[:,a.l]); fl,dv=a.wrist(F,H); g=np.radians; f1=np.clip(fl,g(An.FLEX[0]*lim),g(An.FLEX[1]*lim)); d1=np.clip(dv,g(An.DEV[0]*lim),g(An.DEV[1]*lim)); back=(mv(H,a.d0)*F).sum(1)<.05
        t=unit(a.d0-np.tan(f1)[:,None]*a.n0-np.tan(d1)[:,None]*a.a0); c=np.cross(mv(H,t),F); n=np.linalg.norm(c,axis=1); an=np.arctan2(n,(mv(H,t)*F).sum(1)); on=(np.abs(f1-fl)+np.abs(d1-dv)>1e-4)|back; return np.einsum('fij,fjk->fik',rotv(c/np.maximum(n,1e-6)[:,None]*np.where(on,an*part,0)[:,None]),H)
    def palms(s,D,p,m,H,part):
        """the hand turned back round the forearm to where a forearm can turn it"""
        a=s.arms[m]; F=unit(p[:,a.h]-p[:,a.l]); U=unit(p[:,a.l]-p[:,a.u]); h=mv(D[:,a.u],a.h0); h=unit(h-F*(h*F).sum(1,keepdims=True)); pr=a.pron(F,h,H); g=np.radians; return np.einsum('fij,fjk->fik',An.about(F,a.sg*(np.clip(pr,g(An.PRON[0]),g(An.PRON[1]))-pr)*part),H)
    def lean(s,D,p,m,G,H,E,by=.12):
        """the elbow a step toward where the arm complains less"""
        a=s.arms[m]; S=p[:,a.u]; W=G-mv(H,a.g0); d=unit(W-S); T=D[:,a.c]; e=E-d*(E*d).sum(1,keepdims=True); q=np.full(len(G),by); P_=[a.strain(S,W,mv(An.about(d,q*x),e),H,T) for x in(-1,0,1)]; w=np.where(P_[0]<P_[1]-1e-3,-1.,0.); w=np.where((P_[2]<P_[1]-1e-3)&(P_[2]<P_[0]),1.,w); return mv(An.about(d,w*by),e)
    # ------------------------------------------------ arms, shield, weapon
    def strap(s,D,p,phi=0.,tilt=.17,off=0.,lie=None):
        """the shield along the left forearm: its back to the arm, its top up. phi turns it round the arm, tilt takes it
        away from the elbow, off from the whole arm; lie: how much it lies on the ground, face up"""
        F=len(D); g,a,d,n=s.fist(D,p,'l'); el=unit(p[:,BI['lowerarm_l']]-g); f=-n*.55+np.array([-.42,0,-.42])
        if lie is not None: f=unit(f)*(1-lie[:,None])+UP*lie[:,None]*1.6
        f=f-el*(f*el).sum(1,keepdims=True); f=unit(f); f=mv(rotv(el*np.broadcast_to(phi,(F,))[:,None]),f); f=unit(f+el*np.broadcast_to(tilt,(F,))[:,None])       # a little farther from the elbow
        up=UP-f*f[:,1:2]; k=np.linalg.norm(up,axis=1,keepdims=True); alt=unit(np.cross(f,np.cross(np.array([0,0,-1.]),f)))
        if lie is not None: c=unit(np.cross(f,el)); c=c*np.where((c*(p[:,BI['head']]-p[:,BI['pelvis']])).sum(1)<0,-1,1)[:,None]; alt=unit(alt*(1-lie[:,None])+c*lie[:,None])
        w=ss(.12,.45,k); up=unit(up/np.maximum(k,1e-6)*w+alt*(1-w)); z=-f; R=np.stack([np.cross(up,z),up,z],2); return R,g+el*.155+f*(.114+np.broadcast_to(off,(F,)))[:,None],el
    def bend(s,D,p,m,A,pole):
        """a leg bent so that the ankle comes to A, the knee toward `pole`; the foot keeps its way"""
        t,c,f,b=(BI[x+m] for x in('thigh_','calf_','foot_','ball_')); P=s.pos; la=np.linalg.norm(P[c]-P[t]); lb=np.linalg.norm(P[f]-P[c]); S=p[:,t]; d=A-S; L=np.linalg.norm(d,axis=1); L2=np.clip(L,.12,la+lb-.004); d=d/np.maximum(L,1e-6)[:,None]; A=S+d*L2[:,None]; e=unit(pole-d*(pole*d).sum(1,keepdims=True)); ca=np.clip((la*la+L2*L2-lb*lb)/(2*la*L2),-1,1); K=S+(d*ca[:,None]+e*np.sqrt(1-ca*ca)[:,None])*la
        D[:,t]=arcs(mv(D[:,t],P[c]-P[t]),K-S)@D[:,t]; p[:,c]=K; D[:,c]=arcs(mv(D[:,c],P[f]-P[c]),A-K)@D[:,c]; o=p[:,f].copy(); p[:,f]=A; p[:,b]+=A-o
    def leg(s,D,p,m,at,pole,turn=0.):
        """a foot brought to `at` (the ankle), the knee toward `pole`"""
        t,c,f,b=(BI[x+m] for x in('thigh_','calf_','foot_','ball_')); P=s.pos; la=np.linalg.norm(P[c]-P[t]); lb=np.linalg.norm(P[f]-P[c]); S=p[:,t]; d=np.asarray(at,float)-S; L=np.linalg.norm(d,axis=1); L2=np.clip(L,.1,la+lb-.004); d=d/L[:,None]; e=np.asarray(pole,float)-d*(d@np.asarray(pole,float))[:,None]; e=unit(e); ca=np.clip((la*la+L2*L2-lb*lb)/(2*la*L2),-1,1); K=S+(d*ca[:,None]+e*np.sqrt(1-ca*ca)[:,None])*la; A=S+d*L2[:,None]
        D[:,t]=arcs(np.broadcast_to(P[c]-P[t],K.shape),K-S); p[:,c]=K; D[:,c]=arcs(np.broadcast_to(P[f]-P[c],K.shape),A-K); p[:,f]=A; D[:,f]=rotv(np.array([0,turn,0.])); D[:,b]=D[:,f]; p[:,b]=A+mv(D[:,f],P[b]-P[f])
    def eased(s,D,p,loop,most_=100.):
        """the thighs never fold so far on the belly that no skirt could follow: the leg is let down, and stretched along
        the ground if there is no room below"""
        F=len(D); q=np.arange(F)
        for m in 'lr':
            t,c,f=(BI[x+m] for x in('thigh_','calf_','foot_')); u0=unit(s.pos[c]-s.pos[t]); A0=p[:,f].copy(); K0=unit(p[:,c]-p[:,t]); A=A0.copy()
            fold=lambda:np.degrees(np.arccos(np.clip((unit(np.einsum('fji,fj->fi',D[:,0],p[:,c]-p[:,t]))*u0).sum(1),-1,1)))
            if fold().max()<=most_: continue
            for it in range(14):
                e=np.maximum(fold()-most_,0)
                if e.max()<1: break
                k=p[:,c]-p[:,t]; ax=np.cross(k,-D[:,0,:,1]); ax=ax/np.maximum(np.linalg.norm(ax,axis=1,keepdims=True),1e-6); Q=rotv(ax*np.radians(np.minimum(e,25))[:,None]*.8); h=p[:,t]; A=h+mv(Q,p[:,f]-h); low=A[:,1]<.10; flat=unit((A-h)*[1,0,1]); A=np.where(low[:,None],np.stack([A[:,0],np.full(F,.10),A[:,2]],1)+flat*(.05*(e>1))[:,None],A); s.bend(D,p,m,A,mv(Q,unit(k)*.4)+UP*.15*low[:,None])
            d=smooth(p[:,f]-A0,1.2,loop); s.bend(D,p,m,A0+d,unit(p[:,c]-p[:,t]))
    def laid(s,D,p,loop):
        """who falls, lies or sits: the ground bears him, nothing of him goes under it. Returns how much he lies (0..1)"""
        s.eased(D,p,loop,90.); F=len(D); least=lambda ks,ts,na=12:np.min([s.skin(D,p,k,ts,na)[0][...,1].min(1) for k in ks],0)
        for it in range(4):
            tr=np.minimum(np.minimum(least(('hips','belly','waist','chest'),(-.12,0,.12)),least(('head',),(0,.1,.2,.3))),least(('thigh_l','thigh_r'),(.1,.35,.6,.9))); tr=np.minimum(tr,least(('calf_l','calf_r'),(0.,.12)))
            ft=[least(('foot_'+m,),(-.4,0,.5,1.)) for m in 'lr']; down=ss(.30,.08,tr)
            low=np.minimum(tr,np.minimum(*ft)*(1-down)+tr*down); y=-low
            if loop: y=np.full(F,y.max())
            else:
                y=np.maximum(y,np.maximum(np.r_[y[1:],y[-1:]],np.r_[y[:1],y[:-1]])*.5+y*.5); y=smooth(y,1.2,False)
            p[...,1]+=y[:,None]
            for m in 'lr':
                f,c,t=(BI[x+m] for x in('foot_','calf_','thigh_')); low=np.minimum(least(('foot_'+m,),(-.4,0,.5,1.)),least(('calf_'+m,),(.55,.85))); up=np.maximum(.004-low,0); up=smooth(up,.8,loop) if up.max()>0 else up
                kn=np.clip(.004-least(('calf_'+m,),(0.,.12)),0,.05); pole=unit(p[:,c]-p[:,t])*.2+UP*kn[:,None]; s.bend(D,p,m,p[:,f]+UP*up[:,None],pole)
        return ss(.62,.30,p[:,BI['spine_03'],1])
    def through(s,R,T,X,hand,rad=.012):
        """a weapon or an arm (points X along it, in order, hand first or not) against the shield: where it goes through the
        board, the shortest way out: round an edge, or back to the side of the hand. Returns depth, way out, point"""
        Z=s.get('shield'); F,n=X.shape[:2]; o=np.zeros(F); W=np.zeros((F,3)); at=np.zeros(F,int)
        if Z is None: return o,W,at
        oc=Z[0]<8; a,b=np.nonzero(oc); xs=-.48+.04*(np.arange(24)+.5); ys=-.64+.04*(np.arange(32)+.5); mid=(Z[0]+Z[1])/2; A=np.stack([np.ones(len(a)),xs[a]**2],1); k=np.linalg.lstsq(A,mid[a,b],rcond=None)[0]; th=.5*np.percentile((Z[1]-Z[0])[oc],80)+rad
        x0,x1=xs[a].min()-.02-rad,xs[a].max()+.02+rad; y0,y1=ys[b].min()-.02-rad,ys[b].max()+.02+rad
        # the pointed foot of a shield: how wide it is at each height
        wl=np.array([np.min(xs[oc[:,j]]) if oc[:,j].any() else 0. for j in range(32)])-.02-rad; wr=np.array([np.max(xs[oc[:,j]]) if oc[:,j].any() else 0. for j in range(32)])+.02+rad
        q=np.einsum('fji,fnj->fni',R,X-T[:,None]); zz=q[...,2]-(k[0]+k[1]*np.clip(np.abs(q[...,0]),0,.4)**2); f=np.arange(F); hs=np.sign(np.einsum('fji,fj->fi',R,hand-T)[:,2]+1e-9)
        # where the line passes from one side to the other
        s0,s1=zz[:,:-1],zz[:,1:]; cr=(s0>0)!=(s1>0); w=(s0/np.where(np.abs(s0-s1)<1e-9,1e-9,s0-s1))[...,None]; C=q[:,:-1]*(1-w)+q[:,1:]*w; j=np.clip(((C[...,1]+.64)/.04).astype(int),0,31); inn=cr&(C[...,1]>y0)&(C[...,1]<y1)&(C[...,0]>wl[j])&(C[...,0]<wr[j])
        hit=inn.any(1); i=inn.argmax(1); c=C[f,i]; jj=j[f,i]; far=np.where((zz*hs[:,None]<0)&(q[...,0]>x0)&(q[...,0]<x1)&(q[...,1]>y0)&(q[...,1]<y1),np.abs(zz),0).max(1)+th
        cost=np.stack([wr[jj]-c[:,0],c[:,0]-wl[jj],y1-c[:,1],(c[:,1]-y0)*1.3,far],1); cs=np.where(hit[:,None],cost,.0); wt=gaussian_filter1d(hit.astype(float),2.,axis=0)[:,None]+1e-6; cs=gaussian_filter1d(cs,2.,axis=0)/wt; pick=cs.argmin(1); way=np.array([[1.,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1]])[pick]; way=np.where((pick==4)[:,None],way*hs[:,None],way)
        o=np.where(hit,cost[f,pick],0); W=np.einsum('fij,fj->fi',R,way); at=i
        # not through it, but too near its face
        j2=np.clip(((q[...,1]+.64)/.04).astype(int),0,31); near=(q[...,1]>y0)&(q[...,1]<y1)&(q[...,0]>wl[j2])&(q[...,0]<wr[j2]); d=np.where(near,th-np.abs(zz),0); d=np.maximum(d,0); e=d.argmax(1); g=(~hit)&(d[f,e]>0); o=np.where(g,d[f,e],o); W=np.where(g[:,None],R[:,:,2]*np.sign(zz[f,e])[:,None],W); at=np.where(g,e,at); return o,W,at
    def settle(s,D,p,lie,others,loop):
        """the best way for the shield to sit on the arm, frame by frame, tried out: turned round the forearm, tilted, off
        it, so that neither the body nor his own arm goes through it, and without jumps"""
        F=len(D); q=np.arange(F); cs=[(a,b,c) for a in np.linspace(-1.1,1.1,12) for b in(.02,.12,.22,.34,.48,.62) for c in(0.,.03)]; C_=len(cs); B_=V.spread(s.get('off'),34); Z=s.get('shield'); cost=np.zeros((F,C_)); X=[]
        Xu=s.skin(D,p,'uarm_l',(.35,.6,.8,.95),8,-.004)[0]; Xf=np.concatenate([s.skin(D,p,'fore_l',(.1,.4,.7,1.),8,-.020)[0],s.skin(D,p,'hand_l',(.5,1.),6,-.016)[0]],1)
        for i,(a,b,c) in enumerate(cs):
            R,T,_=s.strap(D,p,a,b,c,lie); X.append(T[:,None]+np.einsum('fij,nj->fni',R,B_))
            for Y,k in((Xu,1.3),(Xf,1.)):
                u=np.einsum('fji,fnj->fni',R,Y-T[:,None]); x=((u[...,0]+.48)/.04).astype(int); y=((u[...,1]+.64)/.04).astype(int); ok=(x>=0)&(x<24)&(y>=0)&(y<32); zt=np.where(ok,Z[1][np.clip(x,0,23),np.clip(y,0,31)],-9); pen=np.where((zt>-8)&(zt-u[...,2]<.35),np.maximum(zt+.004-u[...,2],0),0); cost[:,i]+=k*pen.max(1)
            cost[:,i]+=.016*abs(a)+.030*abs(b-.17)+.25*c
        X=np.concatenate(X,1); d,n=s.deep(D,p,X,tuple(x for x in TRUNK if x!='clav_l')+LEGS,.008); d2,_=others(X,.004); d=np.maximum(np.maximum(d,d2),0).reshape(F,C_,-1); cost+=d.max(2)
        cv=np.array(cs); step=.05*np.abs(cv[:,None,0]-cv[None,:,0])+.06*np.abs(cv[:,None,1]-cv[None,:,1])+.4*np.abs(cv[:,None,2]-cv[None,:,2]); seq=np.r_[q,q,q] if loop else q; J=cost[seq[0]].copy(); back=[]
        for f in seq[1:]: M=J[:,None]+step*2.; k=M.argmin(0); back.append(k); J=M[k,np.arange(C_)]+cost[f]
        path=[int(J.argmin())]
        for k in back[::-1]: path.append(int(k[path[-1]]))
        path=np.array(path[::-1]); path=path[F:2*F] if loop else path; v=cv[path]; return smooth(v[:,0],1.6,loop),smooth(v[:,1],1.6,loop),smooth(v[:,2],1.6,loop)
    def run(s,D,p,loop,blade=None,far=None,shield=False,horse=False,free='',steps=50,main='r',skirt=None,ground=True,lie=None):
        """D, p are changed in place. blade: (points of the weapon in its own space, grip at 0, +Y the point; its way in the
        fist (F,3,3)); far: where the other hand holds the shaft; shield: he has one on the left arm; skirt: (points, ways out)
        of the cloth he wears; free: hands left alone; lie: how much he lies"""
        from scipy.spatial.transform import Rotation as Ro
        F=len(D); out={}; st={}; o='l' if main=='r' else 'r'; q=np.arange(F)
        for m in 'lr':
            G,_,_,_=s.fist(D,p,m); k=BI['hand_'+m]; st[m]=[G.copy(),D[:,k].copy(),unit(p[:,BI['lowerarm_'+m]]-p[:,BI['upperarm_'+m]])*.25]
        if shield and 'l' not in free: up=st['l'][0][:,1]-p[:,BI['spine_03'],1]; st['l'][0][:,1]-=.10*ss(-.22,.02,up)*(1-(lie if lie is not None else 0))           # the rim below the eyes
        # first of all, an arm at ease
        round_=s.kit in('spear','pike','throw','lancer'); held_o=far is not None
        if blade is not None: loc_=np.einsum('fji,fjk->fik',st[main][1],blade[1])
        for m in 'lr':
            if m in free: continue
            r=(1. if round_ or loop or lie is not None else .5) if m==main and blade is not None else 1.; H,E=s.posture(D,p,m,*st[m],loop,r,flip=held_o and m==o and s.kit not in('gun','horsegun'),edged=m==main and not round_); st[m][1]=H; st[m][2]=E; s.place(D,p,m,*st[m])
        if blade is not None: blade=(blade[0],np.einsum('fij,fjk->fik',st[main][1],loc_))
        G0={m:st[m][0].copy() for m in 'lr'}; H0={m:st[m][1].copy() for m in 'lr'}; far0=None if far is None else float(np.mean(far)); fr_=None if far is None else np.broadcast_to(np.asarray(far,float),(F,)).copy(); phi=np.zeros(F); tilt=np.full(F,.17); off=np.zeros(F); held=None
        if blade is not None:
            pts,Rw=blade; loc=np.einsum('fji,fjk->fik',H0[main],Rw); y0,y1=pts[:,1].min(),pts[:,1].max(); rod=np.stack([np.zeros(48),np.linspace(y0,y1,48),np.zeros(48)],1); allp=np.vstack([pts,rod]); np_=len(pts)
        board=s.get('off') if shield else None
        def others(X,g,cloth=True):
            d=np.full(X.shape[:2],-9.); n=np.zeros_like(X)
            if ground: d=g+.004-X[...,1]; n=np.broadcast_to(UP,X.shape).copy()
            if skirt is not None and cloth: d2,n2=nearest(X,*skirt); d2=d2+g; w=d2>d; d=np.where(w,d2,d); n=np.where(w[...,None],n2,n)
            if horse: d2,n2=s.horse(X,g); w=d2>d; d=np.where(w,d2,d); n=np.where(w[...,None],n2,n)
            return d,n
        def most(a,b): w=b[0]>a[0]; return np.where(w,b[0],a[0]),np.where(w[...,None],b[1],a[1])
        def arm(m,k):
            G,H,E=st[m]; s.place(D,p,m,G,H,E); e='l' if m=='r' else 'r'; body=tuple(x for x in TRUNK if x!='clav_'+m)+LEGS; two=far is not None or main=='l'
            Xf,tf=s.skin(D,p,'fore_'+m,(.15,.4,.65,.9)); Xh,th=s.skin(D,p,'hand_'+m,(.35,1.),6); Xu,tu=s.skin(D,p,'uarm_'+m,(.62,.82,1.)); X=np.concatenate([Xf,Xh],1); t=np.r_[tf,np.full(len(th),1.12)]
            d,n=s.deep(D,p,X,body,.006); d,n=most((d,n),others(X,.004))
            if not two and e not in free: d,n=most((d,n),s.deep(D,p,X,('uarm_'+e,'fore_'+e,'hand_'+e),.002))
            du,nu=s.deep(D,p,Xu,('hips','belly','waist','chest','head'),-.012); du,nu=most((du,nu),others(Xu,.0)); d=np.maximum(d,0); du=np.maximum(du,0)
            c=n*d[...,None]; w=ss(.0,1.,t); i=(d*w).argmax(1); G+=.55*c[q,i]*w[i][:,None]; w=1-ss(.2,1.05,t); i=(d*w).argmax(1); E+=2.2*c[q,i]*w[i][:,None]; i=du.argmax(1); E+=2.0*nu[q,i]*du[q,i][:,None]; G+=.12*nu[q,i]*du[q,i][:,None]
            # the hand goes on from the forearm, as far as may be: a wrist does not break
            E=E+(s.lean(D,p,m,G,H,E)-E)*.5; armed=(m==main and blade is not None) or two; H=s.wrists(D,p,m,H,.30 if armed else .6)
            if not armed or lie is not None:
                # an empty hand, or that of one who falls, goes where the arm can take it
                H=s.palms(D,p,m,H,.6 if not armed else .4); a=s.arms[m]; T=D[:,a.c]; S=p[:,a.u]; hard=np.clip(a.strain(S,G-mv(H,a.g0),E,H,T)-1.,0,6)/6; ease=S+mv(T,np.array([-a.sg*.10,-.36,-.24])); G=G+(ease-G)*(.10*hard)[:,None]
            st[m][1]=H
            hd=mv(D[:,BI['hand_'+m]],s.g[m][2]); fw=unit(p[:,BI['hand_'+m]]-p[:,BI['lowerarm_'+m]]); bent=ss(.45,-.2,(hd*fw).sum(1)); E+=(p[:,BI['hand_'+m]]-hd*.27-p[:,BI['lowerarm_'+m]])*.10*bent[:,None]
            st[m][0]=G; l=np.linalg.norm(E,axis=1,keepdims=True); st[m][2]=E*np.minimum(1,.5/np.maximum(l,1e-6))
        for k in range(steps):
            for m in 'lr':
                if m not in free: arm(m,k)
            if shield:
                if k in(3,13,23,32,39): phi,tilt,off=s.settle(D,p,lie,others,loop)
                R,T,el=s.strap(D,p,phi,tilt,off,lie); X=T[:,None]+np.einsum('fij,nj->fni',R,board); d,n=s.deep(D,p,X,tuple(x for x in TRUNK if x!='clav_l')+LEGS,.010); d,n=most((d,n),others(X,.006)); d=np.maximum(d,0)
                i=d.argmax(1); c=n[q,i]*d[q,i][:,None]; rr=X[q,i]-T; st['l'][0]+=.42*c; st['l'][2]+=.35*c
            if blade is not None:
                G,H,_=st[main]
                if far is not None and o not in free and held is not None: G=G+.6*(st[o][0]-held)-.5*(st[o][0]-s.fist(D,p,o)[0])       # the shaft follows what the other hand gives way, and comes to it where it cannot reach
                Rn=np.einsum('fij,fjk->fik',H,loc); X=G[:,None]+np.einsum('fij,nj->fni',Rn,allp); y=allp[:,1]; d,n=s.deep(D,p,X,TRUNK+LEGS,.010); d,n=most((d,n),others(X,.012))
                d3,n3=s.deep(D,p,X,('uarm_'+main,),.006); d,n=most((d,n),(d3,n3)); d3,n3=s.deep(D,p,X,('fore_'+main,),.0); d,n=most((d,n),(np.where(np.abs(y)>.16,d3,-9.),n3))
                if o not in free or main=='l':
                    d3,n3=s.deep(D,p,X,('uarm_'+o,'fore_'+o),.004); d,n=most((d,n),(np.where(np.abs(y[None]-fr_[:,None])>.16,d3,-9.) if far is not None else d3,n3))
                d=np.maximum(d,0)
                if shield:
                    v,wv,i=s.through(R,T,X[:,np_:],G); give=np.where(v>0,.5,0); c=wv*v[:,None]; d[q,np_+i]=np.where(v>0,np.maximum(v*.7,d[q,np_+i]),d[q,np_+i]); n[q,np_+i]=np.where((v>0)[:,None],wv,n[q,np_+i]); st['l'][0]-=.35*c*(v<.5)[:,None]
                    e_=p[:,BI['lowerarm_'+main]]; line=e_[:,None]*(1-np.linspace(0,1.25,9))[None,:,None]+p[:,None,BI['hand_'+main]]*np.linspace(0,1.25,9)[None,:,None]; v,wv,i=s.through(R,T,line,e_,.055); c=wv*v[:,None]; G=G+.35*c; st['l'][0]-=.35*c*(v<.5)[:,None]
                for side in(y>=0,y<0):
                    if not side.any(): continue
                    dd=np.where(side,d,0); i=dd.argmax(1); c=n[q,i]*dd[q,i][:,None]; rr=X[q,i]-G; L=np.maximum((rr*rr).sum(1),1e-4); lever=ss(.10,.30,np.sqrt(L)); w=np.cross(rr,c)/np.maximum(L,.04)[:,None]*(.62*lever)[:,None]; H=np.einsum('fij,fjk->fik',rotv(w),H); G=G+c*(.62*(1-.65*lever))[:,None]
                # he gives way, he does not turn his weapon about
                if lie is None and k<steps-4:
                    # and comes back to the way he meant it to point: the point is what the blow is about, a fist can hold a little askew
                    back=Ro.from_matrix(np.einsum('fij,fkj->fik',H0[main],H)).as_rotvec()*(.34 if far is not None else .16); H=np.einsum('fij,fjk->fik',rotv(back),H)
                rv=Ro.from_matrix(np.einsum('fij,fkj->fik',H,H0[main])).as_rotvec(); l=np.linalg.norm(rv,axis=1); mx=.62 if lie is None else .75+1.6*lie; H=np.where((l>mx)[:,None,None],np.einsum('fij,fjk->fik',rotv(rv*(mx/np.maximum(l,1e-6))[:,None] if np.ndim(mx) else rv*(mx/np.maximum(l,1e-6))[:,None]),H0[main]),H); g_=G-G0[main]; l=np.linalg.norm(g_,axis=1); mx=.24 if lie is None else .30+.45*lie; G=G0[main]+g_*np.minimum(1,mx/np.maximum(l,1e-6))[:,None]
                st[main][0]=G; st[main][1]=H; Rn=np.einsum('fij,fjk->fik',H,loc)
                if far is not None and o not in free:
                    yy=Rn[:,:,1]
                    if far0<0 and lie is None:
                        # both hands work before the chest: the one on the butt slides up the shaft rather than go behind him
                        b=BI['spine_03']; hz=lambda q:np.einsum('fji,fj->fi',D[:,b],q-p[:,b])[:,2]; G=G+D[:,b,:,2]*np.minimum(-.10-hz(G),0)[:,None]*.35; st[main][0]=G; a_=hz(G); sl=np.einsum('fj,fj->f',D[:,b,:,2],yy); w_=np.where(sl<-.05,np.clip((-.12-a_)/np.minimum(sl,-.05),far0,-.13),far0); fr_=smooth(np.maximum(w_,far0),1.2,loop)
                    st[o][0]=G+yy*fr_[:,None]; held=st[o][0].copy(); a=np.einsum('fij,j->fi',st[o][1],s.g[o][1]); sg=np.sign((a*yy).sum(1))[:,None]
                    # a shaft may lie a little askew across the palm (20 degrees), and he takes hold of it anew where he now stands
                    c=np.cross(a,yy*sg); n=np.linalg.norm(c,axis=1); an=np.arctan2(n,(a*yy*sg).sum(1)); st[o][1]=np.einsum('fij,fjk->fik',rotv(c/np.maximum(n,1e-6)[:,None]*np.maximum(an-.35,0)[:,None]),st[o][1])
                    if k in(16,34): H_,E_=s.posture(D,p,o,*st[o],loop,1.,flip=s.kit not in('gun','horsegun')); st[o][1]=H_; st[o][2]=E_; H0[o]=H_.copy()
            if k in SOOTHE and k<steps-6:
                # no jerks: what he gives way is spread over the frames before and after
                sig=SOOTHE[k]
                for m in 'lr':
                    if m in free: continue
                    st[m][0]=G0[m]+smooth(st[m][0]-G0[m],sig,loop); st[m][2]=smooth(st[m][2],sig,loop); Q=np.einsum('fij,fkj->fik',st[m][1],H0[m]); rv=smooth(Ro.from_matrix(Q).as_rotvec(),sig,loop); st[m][1]=np.einsum('fij,fjk->fik',rotv(rv),H0[m])
                if held is not None: held=st[o][0].copy()
        # nothing jumps: hands and elbows go smoothly from frame to frame
        sg=.8 if lie is None else 1.5
        for m in 'lr':
            if m in free: continue
            G,H,E=st[m]; s.place(D,p,m,G,H,E); rv=Ro.from_matrix(np.einsum('fij,fkj->fik',H,H0[m])).as_rotvec(); G=G0[m]+smooth(G-G0[m],sg,loop); H=np.einsum('fij,fjk->fik',rotv(smooth(rv,sg,loop)),H0[m]); S=p[:,BI['upperarm_'+m]]; dr=unit(p[:,BI['hand_'+m]]-S); e=p[:,BI['lowerarm_'+m]]-S; e=e-dr*(e*dr).sum(1,keepdims=True); e=smooth(e,1.2 if lie is None else 2.2,loop); st[m]=[G,H,e*.5/np.maximum(np.linalg.norm(e,axis=1,keepdims=True),1e-4)]
        for m in 'lr':
            if m in free:
                s.true(D,p,m)
                if m!=main or s.kit=='plain':
                    # what this hand does it does just there: only the hand itself is turned to where the wrist can go
                    G=s.fist(D,p,m)[0]; H=D[:,BI['hand_'+m]].copy(); H1=H; E=p[:,BI['lowerarm_'+m]]-p[:,BI['upperarm_'+m]]; T=D[:,BI['spine_03']]
                    for _ in range(5): H1=s.wrists(D,p,m,s.palms(D,p,m,H1,.7),.7); E=s.lean(D,p,m,G,H1,E); s.place(D,p,m,G,H1,E)
                    rv=smooth(Ro.from_matrix(np.einsum('fij,fkj->fik',H1,H)).as_rotvec(),.8,loop); s.place(D,p,m,G,np.einsum('fij,fjk->fik',rotv(rv),H),smooth(E,.8,loop))
                continue
            # and no hand is quicker than a hand can be
            G=st[m][0]; T=D[:,BI['spine_03']]; C=p[:,BI['spine_03']]; L=np.einsum('fji,fj->fi',T,G-C)
            for _ in range(40):
                v=np.linalg.norm((np.roll(L,-1,0)-L) if loop else np.diff(L,axis=0,append=L[-1:]),axis=1); far_=np.maximum(v-.34,0)
                if far_.max()<.01: break
                w=smooth(np.clip(np.maximum(far_,np.roll(far_,1) if loop else np.r_[0,far_[:-1]])*14,0,1),1.2,loop)[:,None]; w=np.clip(w*1.6,0,1); L=L*(1-w)+smooth(L,1.4,loop)*w
            st[m][0]=C+mv(T,L); s.place(D,p,m,*st[m])
            if lie is not None or not ((m==main and blade is not None) or far is not None or main=='l'):
                # the last word is the arm's; who falls lets what he holds turn in his hand
                H=st[m][1]
                for _ in range(4): H=s.wrists(D,p,m,s.palms(D,p,m,H,.8),.8); s.place(D,p,m,st[m][0],H,st[m][2])
                rv=smooth(Ro.from_matrix(np.einsum('fij,fkj->fik',H,H0[m])).as_rotvec(),.7,loop); s.place(D,p,m,st[m][0],np.einsum('fij,fjk->fik',rotv(rv),H0[m]),st[m][2])
        if shield: R,T,_=s.strap(D,p,phi,tilt,off,lie); out['shield']=(R,T)
        if blade is not None: out['blade']=np.einsum('fij,fjk->fik',st[main][1],loc)
        return out
SOOTHE={9:1.8,18:1.5,27:1.2,35:1.0,41:.8}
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
def most(a,b): w=b[0]>a[0]; return np.where(w,b[0],a[0]),np.where(w[...,None],b[1],a[1])
class Hang:
    """cloth: skirts, cloaks, and the scabbard, for the kind of soldier that `cl` holds"""
    def __init__(s,cl): s.c=cl; s.pos=cl.pos; s._s={}
    def ropes(s):
        """the innermost cloth, with its share of the panels; the outside, as a net of points"""
        k=s.c.kit
        if k not in s._s:
            P=s.c.get('skirt_in'); P=P[P[:,1]<BELT-.015]; O=s.c.get('skirt_out'); s._s[k]=(P,panel_weights(P[:,0],P[:,2]),O,panel_weights(O[...,0].ravel(),O[...,2].ravel()).reshape(O.shape[:2]+(8,))*(O[...,1:2]<BELT))
        return s._s[k]
    def cloth(s,D,p,panels,which=None):
        """the outside of the skirts in each frame: (F,n,3) points and ways out"""
        _,_,O,W=s.ropes()
        if which: O=s.c.get(which); W=panel_weights(O[...,0].ravel(),O[...,2].ravel()).reshape(O.shape[:2]+(8,))*(O[...,1:2]<BELT)
        b=BI['pelvis']; F=len(D); X=np.zeros((F,)+O.shape); hz=HINGES[:8]; rest=1-W.sum(2)
        for k,(R,T) in enumerate(panels): X+=W[None,:,:,k,None]*(np.einsum('fij,abj->fabi',R,O-hz[k])+T[:,None,None])
        X+=rest[None,:,:,None]*(np.einsum('fij,abj->fabi',D[:,b],O-s.pos[b])+p[:,None,None,b]); da=np.roll(X,-1,1)-np.roll(X,1,1); dy=np.concatenate([X[:,:,1:],X[:,:,-1:]],2)-np.concatenate([X[:,:,:1],X[:,:,:-1]],2); N=np.cross(dy,da); N=unit(N); c=X.mean((1,2),keepdims=True)
        if ((X-c)*N).sum(-1).mean()<0: N=-N
        return X.reshape(F,-1,3),N.reshape(F,-1,3)
    def skirt(s,D,p,loop,horse=False,floor=False):
        F=len(D); P,W,_,_=s.ropes(); b=BI['pelvis']; R=D[:,b]; o=p[:,b]; hz=HINGES[:8]
        if floor: k=P[:,1]>.66; P,W=P[k],W[k]          # beyond the knee it cannot follow: it is short enough
        gl=-np.einsum('fji,j->fi',R,UP); out=np.einsum('fi,ki->fk',gl,WAY); dn=-gl[:,1:2]; grav=np.degrees(np.arctan2(out,np.maximum(dn,.05))); flare=np.array([9.,9.,11.,9.,9.,9.,11.,9.]); lo=-55. if floor else -24.; hi=np.array([128.,128.,96.,96.,100.,96.,96.,128.]) if floor else 100.; th0=np.clip(grav*(.6 if floor else .75)-flare*.55,lo,60.)
        # the leg is inside: the cloth starts from where the thigh has carried it
        lb=np.full((F,8),-90.)
        for m,sx in(('l',-1),('r',1)):
            t,c=BI['thigh_'+m],BI['calf_'+m]; u0=unit(s.pos[c]-s.pos[t]); u=unit(np.einsum('fji,fj->fi',R,p[:,c]-p[:,t]))
            for k in range(8):
                x=WAY[k,0]*sx
                if x<-.1: continue
                a=np.degrees(np.arctan2(u@WAY[k],-u[:,1])-np.arctan2(u0@WAY[k],-u0[1])); near=(u@WAY[k])/np.maximum(np.hypot(u[:,0],u[:,2]),1e-6); lb[:,k]=np.maximum(lb[:,k],np.where((near>.75)&(np.hypot(u@WAY[k],u[:,1])>.35),a,-90)*(1. if x>.1 else .92)-4)
        # who sits low has them spread on the ground around him, not hanging into it
        if floor: hh=np.einsum('fj,kj->fk',R[:,1],hz-s.pos[b])+o[:,1:2]; spread_=grav+np.degrees(np.arccos(np.clip((hh-.012)/.42,0,1))); th0=np.where(out<.5,np.maximum(th0,spread_),th0)
        th0=np.clip(np.maximum(th0,lb),lo,hi); th=th0.copy(); lev=ss(.05,.16,BELT-P[:,1]); f3=lambda x:np.maximum(x,np.maximum(np.roll(x,1,0) if loop else np.r_[x[:1],x[:-1]],np.roll(x,-1,0) if loop else np.r_[x[1:],x[-1:]])); last=60
        def at(th):
            Q=rotv(TANG[None]*np.radians(th)[...,None]); X=np.zeros((F,len(P),3)); parts=[]
            for k in range(8):
                r=np.einsum('fij,nj->fni',Q[:,k],P-hz[k]); parts.append(r); X+=W[None,:,k,None]*(r+hz[k])
            return X,parts
        for it in range(last):
            X,r=at(th); w=np.einsum('fij,fnj->fni',R,X-s.pos[b])+o[:,None]; d,n=s.c.deep(D,p,w,('thigh_l','calf_l','thigh_r','calf_r') if not floor else ('thigh_l','thigh_r'),.026 if horse else .016); d=np.maximum(d,0)*lev; d5,n5=s.hips(D,p,w,-.045 if not floor else -.02); d,n=most((d,n),(np.maximum(d5,0)*lev,n5))
            if horse: d2,n2=s.c.horse(w,.008); d,n=most((d,n),(d2*lev,n2))
            nl=np.einsum('fji,fnj->fni',R,n); J=[np.cross(TANG[k],r[k]) for k in range(8)]; g=np.stack([np.einsum('fnj,fnj->fn',J[k],nl)*W[None,:,k] for k in range(8)],2); q=d/np.maximum((g*g).sum(2),1.2e-2); step=np.degrees(q[...,None]*np.maximum(g,0)).max(1)
            if floor:
                # the ground lifts what would hang into it, or presses it to him
                e=np.maximum(.008-w[...,1],0); gu=np.einsum('fji,j->fi',R,UP); g=np.stack([np.einsum('fnj,fj->fn',J[k],gu)*W[None,:,k] for k in range(8)],2); q=e/np.maximum((g*g).sum(2),1.2e-2); z=np.degrees(q[...,None]*g); z=z.max(1)+z.min(1)*(out>=.5); step=step+np.where(step>1.5,np.maximum(z,0),z)
            # its weight brings it down, the leg pushes it up
            fall=.16*(th-th0) if it<34 else 0.; th=np.clip(th+np.clip(step,-12.,12.)*.8-fall*(np.abs(step)<.3),lo,hi)
            if it in(18,34,46): th=np.maximum(smooth(f3(th) if not floor else th,1.0 if it<40 else .6,loop),np.minimum(th0,th))
        th=smooth(th,1.4 if floor else .7,loop); Q=rotv(TANG[None]*np.radians(th)[...,None]); s.left=float(np.percentile(d,99.9)); Rw=np.einsum('fij,fkjl->fkil',R,Q); T=np.einsum('fij,kj->fki',R,hz-s.pos[b])+o[:,None]; return [(Rw[:,k],T[:,k]) for k in range(8)]
    def hips(s,D,p,w,grow):
        """the hips of the man, not the quiver that some archers hang there: that lies on the skirt, it does not spread it"""
        k=s.c.kit; s.c.kit={'bow':'sword','horsebow':'rider'}.get(k,k); o=s.c.deep(D,p,w,('hips',),grow); s.c.kit=k; return o
    def cloak(s,D,p,loop,horse=False,floor=False,panels=None):
        """two lengths of cloth, one hinged at the shoulders, the other to the first at the height of the belt"""
        F=len(D); under=s.cloth(D,p,panels,'skirt_cloaked') if panels is not None and s.c.get('skirt_cloaked') is not None else None; P=s.c.get('cloak'); P=np.array([[0,.9,.3]]) if P is None else P[(P[:,1]<1.32)&(P[:,2]>.03)]
        if horse: P=P[P[:,1]>.78]          # who rides wears it short
        low=ss(1.06,.86,P[:,1]); lev=ss(.10,.28,1.40-P[:,1]); b=BI['spine_03']; R=D[:,b]; o=p[:,b]; ha,hb=HINGES[8],HINGES[9]; X0=np.array([1.,0,0])
        gl=-np.einsum('fji,j->fi',R,UP); g=np.degrees(np.arctan2(gl[:,2],np.maximum(-gl[:,1],.05))); A=np.clip(g*.85,-12,75); B_=np.zeros(F); A0=np.clip(A,-12,20) if floor else A.copy(); tgt=np.maximum(g,0)*.9
        if floor:
            # who sits low has the lower half of it lying behind him on the grass
            A=A0.copy(); yb=(mv(R,mv(rotv(X0[None]*-np.radians(A)[:,None]),hb-ha)+ha-s.pos[b])+o)[:,1]; a=np.degrees(np.arccos(np.clip((yb-.02)/.52,0,1)))
            # on the grass it can go two ways, away from him or along him: the one that stays out of him, without a leap
            t=np.stack([g+a,g-a],1); cost=np.maximum(t-115,0)+np.maximum(-15-t,0)+.05*np.abs(t); J=cost[0]; back=[]
            for f in range(1,F): M=J[:,None]+4.*np.abs(t[f][None]-t[f-1][:,None]); k=M.argmin(0); back.append(k); J=M[k,[0,1]]+cost[f]
            k=int(J.argmin()); way=[k]
            for q in back[::-1]: k=int(q[k]); way.append(k)
            tgt=smooth(np.clip(t[np.arange(F),way[::-1]],-15,115),1.5,loop); B_=np.clip(tgt-A,-90,110)
        for it in range(44 if not floor else 60):
            Qa=rotv(X0[None]*-np.radians(A)[:,None]); Qb=np.einsum('fij,fjk->fik',Qa,rotv(X0[None]*-np.radians(B_)[:,None])); ra=np.einsum('fij,nj->fni',Qa,P-ha); mb=np.einsum('fij,j->fi',Qa,hb-ha); rb=np.einsum('fij,nj->fni',Qb,P-hb)+mb[:,None]; r=ra*(1-low[None,:,None])+rb*low[None,:,None]; X=r+ha; w=np.einsum('fij,fnj->fni',R,X-s.pos[b])+o[:,None]
            d,n=s.c.deep(D,p,w,('hips','belly','waist','chest','thigh_l','calf_l','foot_l','thigh_r','calf_r','foot_r'),.008)
            if under is not None: d,n=most((d,n),nearest(w,*under,deep_=.12))
            if horse: d,n=most((d,n),s.c.horse(w,.015))
            d=np.maximum(d,0)*lev; nl=np.einsum('fji,fnj->fni',R,n); Ja=np.cross(-X0,r); Jb=np.cross(-X0,rb-mb[:,None])*low[None,:,None]; ga=(Ja*nl).sum(2); gb=(Jb*nl).sum(2); q=d/np.maximum(ga*ga+gb*gb,6e-3); sa=np.minimum(np.degrees((q*np.maximum(ga,0)).max(1)),10); sb=np.minimum(np.degrees((q*np.maximum(gb,0)).max(1)),14)
            if floor:
                e=np.maximum(.010-w[...,1],0); gu=np.einsum('fji,j->fi',R,UP)[:,None]; ga=(Ja*gu).sum(2); gb=(Jb*gu).sum(2); q=e/np.maximum(ga*ga+gb*gb,6e-3); z=np.degrees(q*ga); sa=sa+.3*np.clip(z.max(1)+z.min(1),-10,10); z=np.degrees(q*gb); sb=sb+np.clip(z.max(1)+z.min(1),-14,14)
            A=A+sa*.55; B_=B_+sb*.55
            # its weight brings it back; below, it falls toward the ground
            if it<30: A=A-.10*np.maximum(A-A0,0)*(sa<.3)
            if it<26: B_=B_-.10*np.clip(A+B_-tgt,0,40)
            A=np.clip(A,-25,110); B_=np.clip(B_,-90,110)
            if it in(12,22,32): A=smooth(A,1.4,loop) if floor else np.maximum(smooth(A,1.4,loop),A0); B_=smooth(B_,1.4,loop)
        A=smooth(A,2. if floor else 1.1,loop); B_=smooth(B_,2. if floor else 1.1,loop); Qa=rotv(X0[None]*-np.radians(A)[:,None]); Qb=np.einsum('fij,fjk->fik',Qa,rotv(X0[None]*-np.radians(B_)[:,None])); mb=np.einsum('fij,j->fi',Qa,hb-ha)
        return [(np.einsum('fij,fjk->fik',R,Qa),mv(R,ha-s.pos[b])+o),(np.einsum('fij,fjk->fik',R,Qb),mv(R,mb+ha-s.pos[b])+o)]
    def side(s,D,p,loop,horse=False,floor=False,cloth=None):
        """the scabbard: swings from the belt, off the leg and over the skirts"""
        F=len(D); b=BI['pelvis']; R=D[:,b]; o=p[:,b]; h=HINGES[10]; P=s.c.get('sheath'); P=np.linspace([-.215,1.03,-.055],[-.312,.43,.268],9) if P is None else P; gl=-np.einsum('fji,j->fi',R,UP); w=np.stack([np.arctan2(gl[:,2],np.maximum(-gl[:,1],.1))*-.6,0*gl[:,0],np.arctan2(-gl[:,0],np.maximum(-gl[:,1],.1))*-.3],1); w=np.clip(w,-.8,.8)
        if floor:
            # it lies back on the grass
            t_=P[P[:,1].argmin()]-h; now=np.einsum('fij,j->fi',R,t_); l=np.linalg.norm(t_); hy=np.einsum('fij,j->fi',R,h-s.pos[b])[:,1]+o[:,1]; low=np.clip(-(hy-.03)/l,-1,1); fl=unit(now*[1,0,1]+(R[:,:,2])*[1,0,1]*.3); want=fl*np.sqrt(1-low**2)[:,None]+UP*low[:,None]; k=(now[:,1]/l<low)[:,None]; from scipy.spatial.transform import Rotation as Ro; w=np.where(k,Ro.from_matrix(arcs(np.broadcast_to(t_,(F,3)),np.einsum('fji,fj->fi',R,want))).as_rotvec(),w); w=smooth(w,1.5,loop)
        for it in range(44):
            Q=rotv(w); r=np.einsum('fij,nj->fni',Q,P-h); X=np.einsum('fij,fnj->fni',R,r+h-s.pos[b])+o[:,None]; d,n=s.c.deep(D,p,X,('thigh_l','calf_l','foot_l','hips','thigh_r','calf_r'),.010)
            if cloth is not None: d,n=most((d,n),nearest(X,*cloth)); 
            if floor: d,n=most((d,n),(.012-X[...,1],np.broadcast_to(UP,X.shape)))
            if horse: d,n=most((d,n),s.c.horse(X,.02))
            lv=np.linalg.norm(P-h,axis=1); d=np.maximum(d,0)*(lv>.10)
            if d.max()<.002: break
            nl=np.einsum('fji,fnj->fni',R,n); f=np.arange(F); i=(d*lv).argmax(1); rr=r[f,i]; c=nl[f,i]*d[f,i][:,None]; dw=np.cross(rr,c)/np.maximum((rr*rr).sum(1),.02)[:,None]; w=w+.7*dw; l=np.linalg.norm(w,axis=1,keepdims=True); w=w*np.minimum(1,2.0/np.maximum(l,1e-6))
            if it in(12,22,32): w=smooth(w,1.3 if it<30 else .8,loop)
        w=smooth(w,2.2 if floor else 1.3,loop); Q=rotv(w); return [(np.einsum('fij,fjk->fik',R,Q),mv(R,h-s.pos[b])+o)]
