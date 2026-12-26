"""What a body can do. The elbow is a hinge: it folds one way only, and the upper arm turns in the shoulder to
point it. The forearm turns the palm up or down, half of it felt along its length. The wrist bends a little. From where
shoulder, elbow, wrist and hand are, these functions tell the turns of the bones that a real arm would have, how far it
is strained, and measure any movement (tools/men/check/joints.py)."""
import numpy as np, body as B
BI=B.BI
def unit(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def dot(a,b): return (a*b).sum(-1)
def mv(R,v): return np.einsum('...ij,...j->...i',R,v)
def about(ax,an):
    """turns round unit axes (F,3) by angles (F,)"""
    x,y,z=ax[...,0],ax[...,1],ax[...,2]; c,s=np.cos(an),np.sin(an); t=1-c
    return np.stack([np.stack([t*x*x+c,t*x*y-s*z,t*x*z+s*y],-1),np.stack([t*x*y+s*z,t*y*y+c,t*y*z-s*x],-1),np.stack([t*x*z-s*y,t*y*z+s*x,t*z*z+c],-1)],-2)
def frame(d,h):
    """d along the bone, h its hinge (made square to d)"""
    d=unit(d); h=unit(h-d*dot(h,d)[...,None]); return np.stack([d,h,np.cross(d,h)],-1)
def angle(a,b,ax):
    """from a to b round ax, both square to it"""
    return np.arctan2(dot(np.cross(a,b),ax),dot(a,b))
def wrap(a): return (a+np.pi)%(2*np.pi)-np.pi
# degrees: from here on it is strained; how far it can really go
PRON=(-70.,75.); FLEX=(-55.,60.); DEV=(-32.,22.); TURN=(-75.,80.)
class Arm:
    """one arm at rest, and the same arm wherever it goes. All angles in radians, the same sign for left and right:
    turned in (palm down) +, turned out (palm up) -; the wrist toward the palm +, toward the back of the hand -;
    toward the thumb +, toward the little finger -; the upper arm turned in +, out -"""
    def __init__(s,pos,grip,m):
        s.m=m; s.sg=1. if m=='l' else -1.; s.u,s.l,s.h,s.c=BI['upperarm_'+m],BI['lowerarm_'+m],BI['hand_'+m],BI['spine_03']
        P=pos; s.U0=unit(P[s.l]-P[s.u]); s.F0=unit(P[s.h]-P[s.l]); h=np.cross(s.U0,s.F0); s.h0=unit(h)
        s.fu0=frame(s.U0,s.h0); s.ff0=frame(s.F0,s.h0); g,a,d,n=grip; s.a0,s.d0,s.n0=a,d,n; s.g0=g-P[s.h]; s.lu=np.linalg.norm(P[s.l]-P[s.u]); s.lf=np.linalg.norm(P[s.h]-P[s.l])
        s.p0=s.pron(s.F0[None],s.h0[None],np.eye(3)[None])[0]
    def pron(s,F,h,H):
        """how far the palm is turned in, from the thumb up"""
        # the thumb without the bend of the wrist: the hand is swung back in line with the forearm
        d=mv(H,s.d0); a=mv(H,s.a0); ax=np.cross(d,F); n=np.linalg.norm(ax,axis=-1); an=np.arctan2(n,dot(d,F)); a=mv(about(ax/np.maximum(n,1e-6)[...,None],np.where(n>1e-6,an,0.)),a)
        t=np.cross(h,F); return s.sg*angle(unit(t),unit(a-F*dot(a,F)[...,None]),F)
    def wrist(s,F,H):
        """(toward the palm, toward the thumb)"""
        d=mv(H,s.d0); a=mv(H,s.a0); n=mv(H,s.n0); return np.arctan2(-dot(F,n),np.maximum(dot(F,d),-.2)),np.arctan2(-dot(F,a),np.maximum(dot(F,d),-.2))
    def turned(s,U,h,T):
        """how far the upper arm is turned in the shoulder, from how it hangs: T the turn of the trunk"""
        u=np.einsum('fji,fj->fi',T,U); k=np.einsum('fji,fj->fi',T,h); u0=np.broadcast_to(s.U0,u.shape); ax=np.cross(u0,u); n=np.linalg.norm(ax,axis=1); h1=mv(about(ax/np.maximum(n,1e-6)[:,None],np.arctan2(n,dot(u0,u))),np.broadcast_to(s.h0,u.shape)); return s.sg*angle(h1,k,u)
    def solve(s,S,W,e,H):
        """the turns of upper arm and forearm with the elbow at S+..., pointing toward e"""
        d=unit(W-S); L=np.clip(np.linalg.norm(W-S,axis=1),.05,s.lu+s.lf-.002); e=unit(e-d*dot(e,d)[:,None]); ca=np.clip((s.lu**2+L*L-s.lf**2)/(2*s.lu*L),-1,1); E=S+(d*ca[:,None]+e*np.sqrt(1-ca*ca)[:,None])*s.lu
        U=unit(E-S); F=unit(W-E); h=unit(np.cross(e,d)); pr=s.pron(F,h,H); tw=s.sg*wrap(pr-s.p0)*.5
        return E,frame(U,h)@s.fu0.T,about(F,tw)@frame(F,h)@s.ff0.T,U,F,h,pr
    def strain(s,S,W,e,H,T):
        """how much the arm complains (0: at ease)"""
        E,_,_,U,F,h,pr=s.solve(S,W,e,H); fl,dv=s.wrist(F,H); tu=s.turned(U,h,T); g=np.degrees
        def over(x,lim,soft): x=g(x); return np.maximum(np.maximum(lim[0]-x,x-lim[1]),0)/soft
        # the elbow hangs if it can; it does not like to be higher than the shoulder, nor behind the back, nor across the chest
        el=np.einsum('fji,fj->fi',T,E-S); up=np.maximum(el[:,1]+.02,0)/.10; low=np.maximum(el[:,1]+.24,0)/.20; back=np.maximum(el[:,2]-.17,0)/.08; cross=np.maximum(s.sg*el[:,0]-.06,0)/.06
        return over(pr,PRON,25)**2+over(fl,FLEX,20)**2+over(dv,DEV,15)**2+over(tu,TURN,25)**2+up**2*.5+.22*low**2+back**2+cross**2
def measure(rig,D,p,arms=None):
    """{joint: degrees per frame} of a movement"""
    out={}; g=np.degrees; P=rig.pos
    for m in 'lr':
        a=(arms or {}).get(m) or Arm(P,rig.grip(m),m); u,l,h=a.u,a.l,a.h; U=unit(p[:,l]-p[:,u]); F=unit(p[:,h]-p[:,l]); hd=np.broadcast_to(a.h0,U.shape)
        hu=mv(D[:,u],hd); bend=g(np.arccos(np.clip(dot(U,F),-1,1))); f=np.einsum('fji,fj->fi',D[:,u],F)
        out['elbow side '+m]=np.where(bend>8,g(np.arcsin(np.clip(dot(F,hu),-1,1))),0); out['elbow bend '+m]=np.where(dot(np.cross(U,F),hu)<0,-bend,bend)
        true=unit(np.cross(U,F)); true=np.where((bend>10)[:,None],true,unit(hu-U*dot(hu,U)[:,None])); pr=a.pron(F,unit(true-F*dot(true,F)[:,None]),D[:,h]); out['forearm '+m]=g(pr); fl,dv=a.wrist(F,D[:,h]); out['wrist '+m]=g(fl); out['wrist side '+m]=g(dv); out['shoulder turn '+m]=g(a.turned(U,true,D[:,a.c]))
        t,c,f_=BI['thigh_'+m],BI['calf_'+m],BI['foot_'+m]; T=unit(p[:,c]-p[:,t]); C=unit(p[:,f_]-p[:,c]); fw=-D[:,t,:,2]; b=g(np.arccos(np.clip(dot(T,C),-1,1))); out['knee '+m]=np.where(dot(C-T,fw)>0,-b,b); sd=D[:,t,:,0]; out['knee side '+m]=np.where(b>10,g(np.arcsin(np.clip(dot(C,sd)-dot(T,sd)*0,-1,1))),0)
    N=np.einsum('fji,fjk->fik',D[:,BI['spine_03']],D[:,BI['head']]); out['head turn']=g(np.arctan2(N[:,0,2],N[:,2,2])); out['head nod']=g(np.arcsin(np.clip(-N[:,1,2],-1,1)))
    N=np.einsum('fji,fjk->fik',D[:,0],D[:,BI['spine_03']]); out['trunk turn']=g(np.arctan2(N[:,0,2],N[:,2,2])); out['trunk bend']=g(np.arccos(np.clip(N[:,1,1],-1,1)))
    return out
LIMITS={'elbow side':(-14,14),'elbow bend':(-4,152),'forearm':(-88,92),'wrist':(-72,78),'wrist side':(-45,32),'shoulder turn':(-95,105),'knee':(-4,155),'knee side':(-26,26),'head turn':(-75,75),'head nod':(-50,55),'trunk turn':(-50,50),'trunk bend':(-1,75)}
