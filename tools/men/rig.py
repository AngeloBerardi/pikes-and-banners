import numpy as np, body as B
from skel import Clip
FL=np.diag([-1.,1.,-1.])      # source looks to +z, the game to -z
CL=B.SRC+'/clips/'
def frame(d,n):
    d=d/np.linalg.norm(d); n=n-d*(n@d); n/=np.linalg.norm(n); return np.stack([d,n,np.cross(d,n)],1)
class Rig:
    def __init__(s,V,J,M):
        P={}; P['pelvis']=(J['l-upper-leg']+J['r-upper-leg'])/2+[0,.03,.0]
        P['spine_01']=J['spine-4']+[0,0,-.0]; P['spine_02']=J['spine-2'].copy(); P['spine_03']=J['spine-1'].copy(); P['neck_01']=J['neck']; P['head']=J['head']
        for m in 'lr':
            P['clavicle_'+m]=J[m+'-clavicle']; P['upperarm_'+m]=J[m+'-shoulder']; P['lowerarm_'+m]=J[m+'-elbow']; P['hand_'+m]=J[m+'-hand']
            P['thigh_'+m]=J[m+'-upper-leg']; P['calf_'+m]=J[m+'-knee']; P['foot_'+m]=J[m+'-ankle']; P['ball_'+m]=J[m+'-foot-1']
        s.P=P; s.J=J; s.names=B.BONES[:22]; s.pos=np.array([P[b] for b in s.names]); s.par=[B.BI[B.PAR[b]] if b in B.PAR else -1 for b in s.names]
        c=Clip(CL+'idle-subtle.glb'); R,T=c.rest; s.si=[c.idx[b] for b in s.names]; s.SR=np.array([FL@R[0,i]@FL for i in s.si]); s.ST=np.array([FL@T[0,i] for i in s.si]); s.srcT=lambda n:FL@T[0,c.idx[n]]
        A=[np.eye(3) for _ in s.names]; BI=B.BI
        for m,sg in(('l',-1.),('r',1.)):
            u=P['lowerarm_'+m]-P['upperarm_'+m]; f=P['hand_'+m]-P['lowerarm_'+m]; h=np.cross(u,f)
            su=s.srcT('lowerarm_'+m)-s.srcT('upperarm_'+m); sf=s.srcT('hand_'+m)-s.srcT('lowerarm_'+m); sh=np.cross(su,[0,0,-1.])
            A[BI['upperarm_'+m]]=frame(su,sh)@frame(u,h).T
            hd,pn=s.hand(m); shd,spn=s.shand(m)
            Ah=frame(shd,spn)@frame(hd,pn).T
            # the forearm: its own hinge at the elbow, half of the twist toward the wrist
            Af=frame(sf,sh)@frame(f,h).T
            tw=Ah@Af.T; ax=sf/np.linalg.norm(sf); v=np.array([tw[2,1]-tw[1,2],tw[0,2]-tw[2,0],tw[1,0]-tw[0,1]]); an=2*np.arctan2(v@ax,1+np.trace(tw))
            s.tw=getattr(s,'tw',{}); s.tw[m]=np.degrees(an)
            A[BI['lowerarm_'+m]]=B.rot(ax,an*.5)@Af; A[BI['hand_'+m]]=Ah
            t=P['calf_'+m]-P['thigh_'+m]; st=s.srcT('calf_'+m)-s.srcT('thigh_'+m); A[BI['thigh_'+m]]=B.arc(t,st)
            t=P['foot_'+m]-P['calf_'+m]; st=s.srcT('foot_'+m)-s.srcT('calf_'+m); A[BI['calf_'+m]]=B.arc(t,st)
            cv=P['upperarm_'+m]-P['clavicle_'+m]; sc=s.srcT('upperarm_'+m)-s.srcT('clavicle_'+m); A[BI['clavicle_'+m]]=np.eye(3)
        s.A=np.array(A); s.leg=1.0
    def hand(s,m):
        J=s.J; h=J[m+'-hand']; d=J[m+'-finger-3-1']-h; a=J[m+'-finger-2-1']-J[m+'-finger-5-1']; n=np.cross(a,d)*(1 if m=='r' else -1); return d,n          # n: out of the palm
    def shand(s,m):
        h=s.srcT('hand_'+m); d=s.srcT('middle_01_'+m)-h; a=s.srcT('index_01_'+m)-s.srcT('pinky_01_'+m); n=np.cross(a,d)*(1 if m=='r' else -1); return d,n          # n: out of the palm
    def grip(s,m):
        """middle of the closed fist and its axes at rest: (point, toward the thumb side, knuckles, palm)"""
        d,n=s.hand(m); d=d/np.linalg.norm(d); J=s.J; a=J[m+'-finger-2-1']-J[m+'-finger-5-1']; a/=np.linalg.norm(a); n=n/np.linalg.norm(n)
        return s.P['hand_'+m]+d*.088+n*.030,a,d,n
    def play(s,name,fps=30,speed=1.0):
        """D[f,b,3,3], p[f,b,3] so that v' = D (v - rest) + p"""
        c=Clip(CL+name+'.glb',fps); D=np.zeros((c.F,22,3,3)); p=np.zeros((c.F,22,3))
        R=np.einsum('ij,fbjk,kl->fbil',FL,c.R[:,s.si],FL); T=c.T[:,s.si]@FL.T
        for b in range(22): D[:,b]=R[:,b]@s.SR[b].T@s.A[b]
        s.fk(D,p,s.pos[0]+(T[:,0]-s.ST[0])*1.027); s.dur=c.dur
        return D,p
    def fk(s,D,p,root):
        p[:,0]=root
        for b in range(1,22): q=s.par[b]; p[:,b]=p[:,q]+np.einsum('fij,j->fi',D[:,q],s.pos[b]-s.pos[q])
def skin(V,M,rest,D,p):
    """one frame"""
    out=np.zeros_like(V)
    for b in range(22):
        w=M[:,b]
        k=w>0
        out[k]+=((V[k]-rest[b])@D[b].T+p[b])*w[k,None]
    return out
