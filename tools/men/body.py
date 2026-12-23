"""MakeHuman base (CC0) -> a man (or a woman) in the game's space: x right, y up, looking to -z, metres;
bones as in BONES, two weights a point, fists closed."""
import json, numpy as np, os, collections
SRC=os.environ.get('MEN_SRC',os.path.expanduser('~/men-src'))          # see README.md
MH=SRC+'/makehuman/makehuman/data/'
BONES=['pelvis','spine_01','spine_02','spine_03','neck_01','head','clavicle_l','upperarm_l','lowerarm_l','hand_l','clavicle_r','upperarm_r','lowerarm_r','hand_r','thigh_l','calf_l','foot_l','ball_l','thigh_r','calf_r','foot_r','ball_r','weapon','off','nock','arrow',
    'sk_fm','sk_fl','sk_sl','sk_bl','sk_bm','sk_br','sk_sr','sk_fr','cloak_a','cloak_b','hip']          # the skirt in eight panels, the cloak in two, what hangs at the hip (clear.py)
BI={b:i for i,b in enumerate(BONES)}
PAR={'spine_01':'pelvis','spine_02':'spine_01','spine_03':'spine_02','neck_01':'spine_03','head':'neck_01'}
for s in 'lr':
    PAR.update({'clavicle_'+s:'spine_03','upperarm_'+s:'clavicle_'+s,'lowerarm_'+s:'upperarm_'+s,'hand_'+s:'lowerarm_'+s,'thigh_'+s:'pelvis','calf_'+s:'thigh_'+s,'foot_'+s:'calf_'+s,'ball_'+s:'foot_'+s})
def read_obj():
    V=[];VT=[];F=[];FT=[];G=[];g=''
    for l in open(MH+'3dobjs/base.obj'):
        t=l.split()
        if not t: continue
        if t[0]=='v': V.append([float(x) for x in t[1:4]])
        elif t[0]=='vt': VT.append([float(x) for x in t[1:3]])
        elif t[0]=='g': g=t[1]
        elif t[0]=='f':
            F.append([int(x.split('/')[0])-1 for x in t[1:]]); FT.append([int(x.split('/')[1])-1 for x in t[1:]]); G.append(g)
    return np.array(V),np.array(VT),F,FT,np.array(G)
_obj=None
def obj():
    global _obj
    if _obj is None: _obj=read_obj()
    return _obj
_tc={}
def target(name):
    if name not in _tc:
        p=MH+'targets/'+name+'.target'
        if not os.path.exists(p):
            os.system('cd '+SRC+'/makehuman && git show HEAD:makehuman/data/targets/%s.target > /tmp/t.tgt 2>/dev/null && mkdir -p %s && cp /tmp/t.tgt %s'%(name,os.path.dirname(p),p))
        i=[];d=[]
        for l in open(p):
            if l[0]=='#' or not l.strip(): continue
            t=l.split(); i.append(int(t[0])); d.append([float(x) for x in t[1:4]])
        _tc[name]=(np.array(i,int),np.array(d).reshape(-1,3))
    return _tc[name]
def shape(mix):
    V=obj()[0].copy()
    for n,w in mix.items():
        if w:
            i,d=target(n); V[i]+=d*w
    return V
MALE={'macrodetails/caucasian-male-young':1.0,'macrodetails/universal-male-young-averagemuscle-averageweight':0.45,'macrodetails/universal-male-young-maxmuscle-averageweight':0.55,
      'macrodetails/proportions/male-young-averagemuscle-averageweight-idealproportions':0.35}
FEMALE={'macrodetails/caucasian-female-young':1.0,'macrodetails/universal-female-young-averagemuscle-averageweight':1.0,'macrodetails/proportions/female-young-averagemuscle-averageweight-idealproportions':0.3}
def joints(V):
    _,_,F,_,G=obj(); J={}
    idx=collections.defaultdict(set)
    for f,g in zip(F,G):
        if g.startswith('joint-'): idx[g[6:]].update(f)
    return {k:V[list(v)].mean(0) for k,v in idx.items()}
W0=None
def weights():
    """vertex x bone weights on my bones, plus finger bones kept apart for the closing of the fist"""
    global W0
    if W0 is None:
        W0=json.load(open(MH+'rigs/default_weights.mhw'))['weights']
    return W0
def mybone(n):
    side='l' if n.endswith('.L') else ('r' if n.endswith('.R') else '')
    b=n.split('.')[0]
    if b=='root' or b.startswith('pelvis'): return 'pelvis'
    if b in('spine05',): return 'pelvis'
    if b=='spine04': return 'spine_01'
    if b=='spine03': return 'spine_02'
    if b in('spine02','spine01') or b.startswith('breast'): return 'spine_03'
    if b.startswith('neck'): return 'neck_01'
    if b.startswith('clavicle'): return 'clavicle_'+side
    if b.startswith('shoulder01'): return 'clavicle_'+side
    if b.startswith('upperarm'): return 'upperarm_'+side
    if b.startswith('lowerarm'): return 'lowerarm_'+side
    if b.startswith(('wrist','finger','metacarpal')): return 'hand_'+side
    if b.startswith('upperleg'): return 'thigh_'+side
    if b.startswith('lowerleg'): return 'calf_'+side
    if b.startswith('foot'): return 'foot_'+side
    if b.startswith('toe'): return 'ball_'+side
    return 'head'
def rot(axis,a):
    axis=np.asarray(axis,float); axis=axis/np.linalg.norm(axis); x,y,z=axis; c,s=np.cos(a),np.sin(a); C=1-c
    return np.array([[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]])
def arc(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b; s=np.linalg.norm(v)
    if s<1e-9: return np.eye(3)
    return rot(v/s,np.arctan2(s,c))
SRC_LEN={'upperarm':0.297,'lowerarm':0.280,'thigh':0.407,'calf':0.433,'spine_01':0.124,'spine_02':0.141,'spine_03':0.175,'neck_01':0.132}
def build(mix, grip=True, height=1.74):
    V=shape(mix); J=joints(V)
    body=sorted({i for f,g in zip(obj()[2],obj()[4]) if g=='body' for i in f})
    lo,hi=V[body][:,1].min(),V[body][:,1].max(); s=height/(hi-lo)
    # MakeHuman: y up, looking to +z, his left at +x -> turn half round
    def conv(p): 
        q=(np.asarray(p)-[0,lo,0])*s; return q*np.array([-1,1,-1])
    V=conv(V); J={k:conv(v) for k,v in J.items()}
    W=weights(); n=len(V)
    M=np.zeros((n,22))
    for b,l in W.items():
        k=BI[mybone(b)]
        for i,w in l: M[i,k]+=w
    M/=np.maximum(M.sum(1,keepdims=True),1e-9)
    if grip: close_fists(V,J,W)
    P={'pelvis':(J['l-upper-leg']+J['r-upper-leg'])/2+[0,0.02,0]}
    P['spine_01']=J['spine-4'] if False else P['pelvis']+[0,0.085,0.0]
    return V,J,M
def close_fists(V,J,W):
    for S,m in(('L','l'),('R','r')):
        hand=J[m+'-hand']; mid=J[m+'-finger-3-1']; idx=J[m+'-finger-2-1']; pin=J[m+'-finger-5-1']
        along=mid-hand; across=idx-pin            # from the little finger to the forefinger
        palm=np.cross(along,across); palm/=np.linalg.norm(palm)
        # the thumb lies on the palm side
        th=J[m+'-finger-1-3']-hand
        if th@palm<0: palm=-palm
        def bend(names,piv,axis,a):
            R=rot(axis,a)
            w=np.zeros(len(V))
            for b in names:
                for i,x in W.get(b,[]): w[i]+=x
            w=np.clip(w,0,1)[:,None]
            V[:]=V*(1-w)+((V-piv)@R.T+piv)*w
            return R
        for f in(2,3,4,5):
            a=[1.15,1.55,0.95]; pts=[J['%s-finger-%d-%d'%(m,f,k)].copy() for k in(1,2,3,4)]
            d=pts[1]-pts[0]; ax=np.cross(d,palm); 
            for k in range(3):
                names=['finger%d-%d.%s'%(f,q,S) for q in range(k+1,4)]
                R=bend(names,pts[k],ax,a[k])
                for q in range(k+1,4): pts[q]=(pts[q]-pts[k])@R.T+pts[k]
        # the thumb closes over the fingers
        pts=[J['%s-finger-1-%d'%(m,k)].copy() for k in(1,2,3,4)]
        for k,(a,mixax) in enumerate(((0.62,1),(0.80,1),(0.75,1))):
            d=pts[k+1]-pts[k]; tgt=palm*0.45+(-across/np.linalg.norm(across))*0.80+along/np.linalg.norm(along)*.35; ax=np.cross(d,tgt)
            R=bend(['finger1-%d.%s'%(q,S) for q in range(k+1,4)],pts[k],ax,a)
            for q in range(k+1,4): pts[q]=(pts[q]-pts[k])@R.T+pts[k]
