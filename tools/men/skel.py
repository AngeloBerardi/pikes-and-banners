import numpy as np

from glb import Glb
def qm(q):
    x,y,z,w=[q[...,i] for i in range(4)]
    m=np.empty(q.shape[:-1]+(3,3))
    m[...,0,0]=1-2*(y*y+z*z); m[...,0,1]=2*(x*y-z*w); m[...,0,2]=2*(x*z+y*w)
    m[...,1,0]=2*(x*y+z*w); m[...,1,1]=1-2*(x*x+z*z); m[...,1,2]=2*(y*z-x*w)
    m[...,2,0]=2*(x*z-y*w); m[...,2,1]=2*(y*z+x*w); m[...,2,2]=1-2*(x*x+y*y)
    return m
class Clip:
    """globals per frame of a glb clip: R[f,node,3,3], T[f,node,3]"""
    def __init__(s,path,fps=30):
        g=Glb(path); j=g.j; N=j['nodes']; s.names=[n.get('name') for n in N]; s.par=[-1]*len(N)
        for i,n in enumerate(N):
            for c in n.get('children',[]): s.par[c]=i
        s.idx={n:i for i,n in enumerate(s.names)}
        rt=np.array([n.get('translation',[0,0,0]) for n in N],float); rq=np.array([n.get('rotation',[0,0,0,1]) for n in N],float)
        s.rest=s.fk(rq[None],rt[None])
        a=j['animations'][0]; s.name=a.get('name')
        end=max(g.acc(a['samplers'][c['sampler']]['input'])[-1,0] for c in a['channels'])
        s.dur=end; F=max(2,int(round(end*fps))+1); ts=np.linspace(0,end,F)
        Q=np.repeat(rq[None],F,0); T=np.repeat(rt[None],F,0)
        for c in a['channels']:
            sm=a['samplers'][c['sampler']]; t=g.acc(sm['input'])[:,0]; v=g.acc(sm['output']); n=c['target']['node']
            if sm.get('interpolation')=='CUBICSPLINE': v=v.reshape(len(t),3,-1)[:,1]
            if c['target']['path']=='rotation':
                v=v.copy()
                for k in range(1,len(v)):
                    if np.dot(v[k],v[k-1])<0: v[k]=-v[k]
                r=np.stack([np.interp(ts,t,v[:,i]) for i in range(4)],1); Q[:,n]=r/np.linalg.norm(r,axis=1,keepdims=True)
            elif c['target']['path']=='translation':
                T[:,n]=np.stack([np.interp(ts,t,v[:,i]) for i in range(3)],1)
        s.R,s.T=s.fk(Q,T); s.F=F
    def fk(s,Q,T):
        M=qm(Q); F,n=T.shape[:2]; R=np.zeros((F,n,3,3)); P=np.zeros((F,n,3)); done=[False]*n
        def go(i):
            if done[i]: return
            p=s.par[i]
            if p<0: R[:,i]=M[:,i]; P[:,i]=T[:,i]
            else:
                go(p); R[:,i]=R[:,p]@M[:,i]; P[:,i]=(R[:,p]@T[:,i][...,None])[...,0]+P[:,p]
            done[i]=True
        for i in range(n): go(i)
        return R,P
