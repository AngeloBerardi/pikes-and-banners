"""Is it a body? For every movement (from the cache of make_men.py, MEN_CACHE) the share of frames in which a joint
goes where no joint goes, and by how much.  python3 tools/men/check/joints.py [sets] [--top N] [--slot S]"""
import sys,os,pickle; sys.path.insert(0,os.path.join(os.path.dirname(__file__),'..'))
import numpy as np, parts as Pt, anatomy as A
def main():
    a=[x for x in sys.argv[1:] if not x.startswith('--')]; top=int(next((x.split('=')[1] for x in sys.argv if x.startswith('--top=')),30)); only=next((x.split('=')[1] for x in sys.argv if x.startswith('--slot=')),None)
    import moves as Mv
    rig=Pt.build().r; arms={m:A.Arm(rig.pos,rig.grip(m),m) for m in 'lr'}; rows=[]; tot={}; n=0; bad=0
    for st in (a[0].split(',') if a else Mv.SETS):
        clips=pickle.load(open(os.path.join(os.environ.get('MEN_CACHE','/tmp/mc'),st+'.pkl'),'rb'))
        for sl,q in clips.items():
            if only and sl not in only.split(','): continue
            D,p=np.asarray(q[0]),np.asarray(q[1]); M=A.measure(rig,D,p,arms); any_=np.zeros(len(D),bool)
            for k,v in M.items():
                name=k[:-2] if k[-2:] in(' l',' r') else k; lo,hi=A.LIMITS[name]; e=np.maximum(np.maximum(lo-v,v-hi),0); w=e>0; any_|=w; t=tot.setdefault(name,[0,0.,0.]); t[0]+=w.sum()/(2 if name!=k else 1); t[1]+=e.sum()/(2 if name!=k else 1); t[2]=max(t[2],e.max())
                if w.any(): rows.append((e.sum()/len(D),st,sl,k,w.mean()*100,v[e.argmax()],int(e.argmax())))
            n+=len(D); bad+=any_.sum()
    print('frames %d, with a joint out of its place %.1f%%'%(n,100*bad/n))
    for k,t in sorted(tot.items(),key=lambda x:-x[1][1]): print('  %-14s %5.1f%% of the frames, %5.1f degrees too far when it is, at most %3.0f'%(k,100*t[0]/n,t[1]/max(t[0],1e-6),t[2]))
    rows.sort(reverse=True)
    for r in rows[:top]: print('%-9s %-6s %-16s %3.0f%% of the frames, up to %4.0f degrees (frame %d)'%(r[1],r[2],r[3],r[4],r[5],r[6]))
main()
