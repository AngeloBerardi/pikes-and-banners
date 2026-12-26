"""Movements recorded on real people: the CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu, free for
any use), in Bruce Hahne's BVH files, brought onto our bones. The first frame of each file is a T pose."""
import os,numpy as np, body as B
from scipy.spatial.transform import Rotation as Ro
SRC=B.SRC+'/cmu/'
MAP={'pelvis':'Hips','spine_01':'LowerBack','spine_02':'Spine','spine_03':'Spine1','neck_01':'Neck','head':'Head'}
for m,M in(('l','Left'),('r','Right')):
    for a,b in(('clavicle','Shoulder'),('upperarm','Arm'),('lowerarm','ForeArm'),('hand','Hand'),('thigh','UpLeg'),('calf','Leg'),('foot','Foot'),('ball','ToeBase')): MAP[a+'_'+m]=M+b
FL=np.diag([-1.,1.,-1.])
class Take:
    """R[f,joint], P[f,joint] in the world, at `fps`, facing as they were"""
    def __init__(s,name,fps=30):
        t=open(SRC+name+'.bvh').read().split('MOTION'); s.names=[]; s.par=[]; off=[]; ch=[]; st=[]
        for l in t[0].splitlines():
            w=l.split()
            if not w: continue
            if w[0] in('ROOT','JOINT','End'): s.names.append(w[1] if w[0]!='End' else s.names[st[-1]]+'_end'); s.par.append(st[-1] if st else -1); off.append([0,0,0]); ch.append([])
            elif w[0]=='{': st.append(len(s.names)-1)
            elif w[0]=='}': st.pop()
            elif w[0]=='OFFSET': off[-1]=[float(x) for x in w[1:4]]
            elif w[0]=='CHANNELS': ch[-1]=w[2:]
        L=t[1].strip().splitlines(); dt=float(L[1].split()[2]); X=np.array([[float(x) for x in l.split()] for l in L[2:] if l.strip()]); n=len(s.names); off=np.array(off)
        rest,X=X[:1],X[1:]; s.dur=(len(X)-1)*dt; ts=np.arange(0,s.dur,1/fps); s.fps=fps
        # smoothed a little on its way from 120 pictures a second to ours
        from scipy.ndimage import gaussian_filter1d
        def fk(X):
            F=len(X); R=np.zeros((F,n,3,3)); P=np.zeros((F,n,3)); k=0
            for j in range(n):
                c=ch[j]; l=np.repeat(np.eye(3)[None],F,0); o=np.repeat(off[j][None],F,0)
                if c:
                    v=X[:,k:k+len(c)]; k+=len(c)
                    if len(c)==6: o=v[:,:3]; v=v[:,3:]
                    l=Ro.from_euler(''.join(a[0] for a in c[-3:]).upper(),v,degrees=True).as_matrix()
                p=s.par[j]
                if p<0: R[:,j]=l; P[:,j]=o
                else: R[:,j]=R[:,p]@l; P[:,j]=P[:,p]+np.einsum('fij,fj->fi',R[:,p],o)
            return R,P
        s.R0,s.P0=[x[0] for x in fk(rest)]; R,P=fk(X); i=np.clip(np.round(ts/dt).astype(int),0,len(X)-1); q=Ro.from_matrix(R.reshape(-1,3,3)).as_quat().reshape(len(R),n,4)
        for f in range(1,len(q)): sg=np.sign((q[f]*q[f-1]).sum(1)); sg[sg==0]=1; q[f]*=sg[:,None]
        q=gaussian_filter1d(q,1.6,axis=0); q/=np.linalg.norm(q,axis=-1,keepdims=True); s.R=Ro.from_quat(q[i].reshape(-1,4)).as_matrix().reshape(len(i),n,3,3); s.P=gaussian_filter1d(P,1.6,axis=0)[i]; s.i={n_:k for k,n_ in enumerate(s.names)}
def play(rig,name,fps=30):
    """D[f,22,3,3], p[f,22,3] on our skeleton (see rig.Rig.play)"""
    from rig import frame
    t=Take(name,fps); g=lambda j:FL@t.P0[t.i[j]]; P=rig.P; J=rig.J; BI=B.BI; A=[np.eye(3) for _ in rig.names]
    for m,M in(('l','Left'),('r','Right')):
        sg=-1. if m=='l' else 1.; u=P['lowerarm_'+m]-P['upperarm_'+m]; f=P['hand_'+m]-P['lowerarm_'+m]; h=np.cross(u,f); su=g(M+'ForeArm')-g(M+'Arm'); sf=g(M+'Hand')-g(M+'ForeArm'); sh=np.cross(su,[0,0,-1.])
        A[BI['upperarm_'+m]]=frame(su,sh)@frame(u,h).T; hd,pn=rig.hand(m); shd=g(M+'FingerBase')-g(M+'Hand') if np.linalg.norm(g(M+'FingerBase')-g(M+'Hand'))>1e-3 else sf; Ah=frame(sf,np.array([0,-1.,0]))@frame(hd,pn).T
        Af=frame(sf,sh)@frame(f,h).T; tw=Ah@Af.T; ax=sf/np.linalg.norm(sf); v=np.array([tw[2,1]-tw[1,2],tw[0,2]-tw[2,0],tw[1,0]-tw[0,1]]); an=2*np.arctan2(v@ax,1+np.trace(tw)); A[BI['lowerarm_'+m]]=B.rot(ax,an*.5)@Af; A[BI['hand_'+m]]=Ah
        A[BI['thigh_'+m]]=B.arc(P['calf_'+m]-P['thigh_'+m],g(M+'Leg')-g(M+'UpLeg')); A[BI['calf_'+m]]=B.arc(P['foot_'+m]-P['calf_'+m],g(M+'Foot')-g(M+'Leg'))
    F=len(t.R); D=np.zeros((F,22,3,3)); p=np.zeros((F,22,3))
    for b,n in enumerate(rig.names): j=t.i[MAP[n]]; D[:,b]=FL@(t.R[:,j]@t.R0[j].T)@FL@A[b]
    leg=lambda q:sum(np.linalg.norm(q[a]-q[b]) for a,b in((0,1),(1,2))); mine=leg([P['thigh_l'],P['calf_l'],P['foot_l']]); his=leg([t.P0[t.i[x]] for x in('LeftUpLeg','LeftLeg','LeftFoot')])
    k=mine/his; rig.fk(D,p,rig.pos[0]+(t.P[:,0]-t.P0[0])@FL.T*k+np.array([0,(t.P0[0][1]-t.P0[t.i['LeftToeBase']][1])*k-rig.pos[0][1]+rig.pos[BI['ball_l']][1],0])); return D,p
