#!/usr/bin/env python3
"""How much room a dressed man takes, measured on the real soldiers and not guessed: for each way of being armed,
the outline of every limb with whatever is worn on it (the widest of all the kinds that move so), the skirts within
and without, the cloak, the scabbard, the weapon, the shield; and the horse. clear.py keeps these out of one another.
  godot --headless --path . --script res://tools/men/check/export_figures.gd -- /tmp/figures
  python3 tools/men/envelope.py /tmp/figures            # writes tools/men/envelope.npz
To be made again when the parts or the weapons change, before the movements."""
import os, sys, numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); NT,NA=18,24
# limb: bones that make it, joint it starts from, joint it goes to (None: straight up)
LIMBS={'hips':((0,),0,None),'belly':((1,),1,None),'waist':((2,),2,None),'chest':((3,),3,None),'neck':((4,),4,None),'head':((5,),5,None),
 'clav_l':((6,),6,7),'uarm_l':((7,),7,8),'fore_l':((8,),8,9),'hand_l':((9,),9,'l'),'clav_r':((10,),10,11),'uarm_r':((11,),11,12),'fore_r':((12,),12,13),'hand_r':((13,),13,'r'),
 'thigh_l':((14,),14,15),'calf_l':((15,),15,16),'foot_l':((16,17),16,17),'thigh_r':((18,),18,19),'calf_r':((19,),19,20),'foot_r':((20,21),20,21)}
CENTRE={'hips':(0,-.030),'belly':(0,-.035),'waist':(0,-.034),'chest':(0,-.028),'neck':(0,-.03),'head':(0,-.055)}          # x, z of the upright axes
def frame(J,k,fist=None):
    _,a,b=LIMBS[k]; o=J[a].copy()
    if b is None: o[0],o[2]=CENTRE[k]; u=np.array([0,1.,0])
    else: q=fist[b] if isinstance(b,str) else J[b]; u=q-o; u=u/np.linalg.norm(u)
    e=np.cross(u,[0,0,1.] if abs(u[2])<.8 else [1.,0,0]); e1=e/np.linalg.norm(e); return o,u,e1,np.cross(u,e1)
def sampled(P,T,keep,step=.013):
    """points spread over triangles"""
    t=T[keep]; A,B,C=P[t[:,0]],P[t[:,1]],P[t[:,2]]; L=np.sqrt(np.maximum.reduce([((A-B)**2).sum(1),((B-C)**2).sum(1),((C-A)**2).sum(1)])); n=np.clip(np.ceil(L/step),1,40).astype(int); o=[];k=[];w=[]
    for m in np.unique(n):
        i=np.flatnonzero(n==m); u,v=np.meshgrid(np.arange(m+1)/m,np.arange(m+1)/m); q=u+v<=1+1e-9; u,v=u[q],v[q]; o.append((A[i][:,None]*(1-u-v)[None,:,None]+B[i][:,None]*u[None,:,None]+C[i][:,None]*v[None,:,None]).reshape(-1,3)); k.append(np.repeat(np.flatnonzero(keep)[i],len(u)))
    return (np.concatenate(o),np.concatenate(k)) if o else (np.zeros((0,3)),np.zeros(0,int))
def spread(X,n):
    """n of the points, as far from one another as may be"""
    if len(X)<=n: return X
    i=[int(np.argmax(np.linalg.norm(X-X.mean(0),axis=1)))]; d=np.linalg.norm(X-X[i[0]],axis=1)
    for _ in range(n-1): j=int(d.argmax()); i.append(j); d=np.minimum(d,np.linalg.norm(X-X[j],axis=1))
    return X[i]
def build(fig,out=HERE+'/envelope.npz'):
    sys.path.insert(0,HERE+'/check'); sys.path.insert(0,HERE); import clash as C
    from scipy.ndimage import maximum_filter
    mv,fs=C.load(fig); J=mv.rest; fist={'l':mv.t[15,C.NB,:3],'r':mv.t[15,C.NB+2,:3]}; E={}
    for i,st in enumerate(C.SETS):
        kinds=[g for g in fs if g.set==i and g.name.endswith('.0') and not(g.lift[g.men]>0).any()];          # who sits cross-legged on an elephant is another matter
        bag={k:[] for k in LIMBS}; more={k:[] for k in('skirt','cloak','sheath','weapon','off')}; cloaked=[]
        for g in kinds:
            b=np.where(g.w<.5,g.b0,g.b1); m=g.men[g.T[:,0]]; tb=b[g.T]; tb=np.where(tb[:,1]==tb[:,2],tb[:,1],tb[:,0]); up=np.mod(g.lift[g.T[:,0]],128)*.02
            for k,(bones,_,_) in LIMBS.items():
                X,_=sampled(g.P,g.T,m&np.isin(tb,bones)); 
                if len(X): bag[k].append(X)
            n=g.N[g.T].mean(1); y=g.P[g.T,1].mean(1); dark=(np.abs(n[:,1])>.9)&(y<.9)
            for k,bones in(('skirt',range(26,34)),('cloak',(34,35)),('sheath',(36,)),('weapon',(22,) if st in('bow','horsebow') else(22,24)),('off',(23,))):
                keep=m&np.isin(tb,list(bones)); keep&=~dark if k=='skirt' else True; X,_=sampled(g.P,g.T,keep,.02)
                if len(X): more[k].append(X-(C_GRIP if k in('weapon','off') else 0))
                if k=='skirt' and len(X) and np.isin(tb[m],(34,35)).any(): cloaked.append(X)
        for k in LIMBS:
            o,u,e1,e2=frame(J,k,fist); R=np.zeros((NT,NA)); q=[X-o for X in bag[k]]
            if not q: continue
            H=np.concatenate([x@u for x in q]); lo,hi=np.percentile(H,.3),np.percentile(H,99.7)
            for x in q:
                h=np.clip(((x@u)-lo)/(hi-lo)*NT,0,NT-1e-6).astype(int); a=(np.floor(np.arctan2(x@e2,x@e1)/(2*np.pi)*NA+.5)%NA).astype(int); np.maximum.at(R,(h,a),np.hypot(x@e1,x@e2))
            for _ in range(8):          # where no point fell, as its neighbours
                z=R==0
                if not z.any(): break
                f=maximum_filter(R,3,mode=('nearest','wrap')); R=np.where(z,f,R)
            E['%s/%s'%(st,k)]=np.concatenate([[lo,hi],np.minimum(R,.34).ravel()]).astype(np.float32)
        # the skirts: the innermost cloth (the legs must stay within) and the outermost thing (arms must stay without)
        def net(X):
            a=(np.floor(np.arctan2(X[:,2],X[:,0])/(2*np.pi)*32+.5)%32).astype(int); y=np.clip((1.02-X[:,1])/.06,0,15).astype(int); r=np.hypot(X[:,0],X[:,2]); key=a*16+y; order=np.lexsort((r,key)); first=order[np.r_[True,key[order][1:]!=key[order][:-1]]]; last_=order[np.r_[key[order][1:]!=key[order][:-1],True]]; S=np.full((32,16,3),np.nan); S[a[last_],y[last_]]=X[last_]
            for c in range(32):
                last=None
                for q in range(16):
                    if np.isnan(S[c,q,0]): S[c,q]=last if last is not None else [np.cos(c*np.pi/16)*.17,1.02,np.sin(c*np.pi/16)*.14]
                    last=S[c,q]
            return X[first],S
        if more['skirt']: a,b_=net(np.concatenate(more['skirt'])); E[st+'/skirt_in']=a.astype(np.float32); E[st+'/skirt_out']=b_.astype(np.float32)
        if cloaked: E[st+'/skirt_cloaked']=net(np.concatenate(cloaked))[1].astype(np.float32)
        if more['cloak']:
            X=np.concatenate(more['cloak']); key=np.clip((X[:,0]+.5)/.07,0,15).astype(int)*32+np.clip((1.45-X[:,1])/.06,0,31).astype(int); order=np.lexsort((X[:,2],key)); f=np.r_[True,key[order][1:]!=key[order][:-1]]; E[st+'/cloak']=X[order[f]].astype(np.float32)
        if more['sheath']: E[st+'/sheath']=spread(np.concatenate(more['sheath']),26).astype(np.float32)
        E[st+'/weapon']=spread(np.concatenate(more['weapon']) if more['weapon'] else np.zeros((1,3)),110).astype(np.float32)
        if more['off']:
            X=np.concatenate(more['off']); E[st+'/off']=spread(X,90).astype(np.float32)
            if st not in('bow','horsebow','plain','gun'):          # a shield as a map: how thick it is at each x, y
                Z=np.stack([np.full((24,32),9.),np.full((24,32),-9.)]); a=np.clip(((X[:,0]+.48)/.04).astype(int),0,23); b_=np.clip(((X[:,1]+.64)/.04).astype(int),0,31); np.minimum.at(Z[0],(a,b_),X[:,2]); np.maximum.at(Z[1],(a,b_),X[:,2]); E[st+'/shield']=Z.astype(np.float32)
    # the horse as it stands, bare or in its trappings
    H=[];N=[]
    for g in fs:
        if g.name in('cav.0','knight.0','ste_horsearch.0'):
            keep=~g.men[g.T[:,0]]; X,t=sampled(g.P,g.T,keep,.05); n=np.cross(g.P[g.T[:,1]]-g.P[g.T[:,0]],g.P[g.T[:,2]]-g.P[g.T[:,0]]); n=-n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9); k=(X[:,1]>.75)&(np.abs(X[:,2])<1.4); H.append(X[k]); N.append(n[t][k])
    H=np.concatenate(H); N=np.concatenate(N); q=np.unique(np.round(H/.03).astype(int),axis=0,return_index=True)[1]; E['horse']=np.concatenate([H[q],N[q]],1).astype(np.float32)
    np.savez_compressed(out,**{k:v.astype(np.float16) if '/' in k and v.size>200 else v for k,v in E.items()}); print('envelope',len(E),'pieces',os.path.getsize(out)//1024,'KB'); return E
C_GRIP=np.array([0,1.,0])
def load(path=HERE+'/envelope.npz'): z=np.load(path); return {k:z[k].astype(np.float64) for k in z.files}
if __name__=='__main__': build(sys.argv[1])
