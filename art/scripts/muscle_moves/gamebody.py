"""The muscle body exactly as MuscleBody.luau builds it (numpy), and posed arms as the game moves them (rigid parts)."""
import sys, math, numpy as np
sys.path.insert(0,__import__("os").path.dirname(__import__("os").path.abspath(__file__)))
import base64,struct,glob
from readmbd import read
ROOT="D:/Powerlifting Roblox/src/server/Economy/"
def readfat(folder):
    b=base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(folder+"/c*.txt")))); assert b[:4]==b"MBF1"
    n,nj=struct.unpack_from("<HB",b,4); p=7; J={}; o={}
    for _ in range(nj):
        L=b[p]; J[b[p+1:p+1+L].decode()]=np.array(struct.unpack_from("<3f",b,p+1+L)); p+=13+L
    for _ in range(n):
        L=b[p]; nm=b[p+1:p+1+L].decode(); nv=struct.unpack_from("<I",b,p+1+L)[0]; p+=5+L
        d=np.frombuffer(b,"<i2",nv*3,p).reshape(-1,3)/2000.; p+=nv*6
        s=np.frombuffer(b,"i1",nv*3,p).reshape(-1,3)/127.; p+=nv*3; o[nm]=(d,s)
    assert p==len(b); return J,o
def load(root=ROOT,fat=None):
    M=read(root+"MuscleBodyData"); L=read(root+"MuscleBodyDataLean"); F=readfat(fat or root+"MuscleBodyDataFat")
    return M,L,F
def size(kg):
    if kg<59: return np.array([kg/59]*3)
    m=kg/59; h=m**.30; w=m**.56; return np.array([w,h,w])   # (GAME_DESIGN 38.2, user 2026-12-11 "120 kg at 7.2": height m^0.30, width m^0.56; was m^0.16 / sqrt(m/h))
def body(S,lv,kg,fatset=None):
    """lv 0, .5 or 1 for all three lifts -> parts {n:(P,N,T)}, joints"""
    (JM,_,M),(JL,_,L),(FJ,F)=S
    thick=min(max((kg-59)/61,0),1); fat=thick*(1-lv); s=size(kg); R={}
    J={}
    for n in JM:
        J[n]=(thick*np.array(JM[n])+(1-thick)*np.array(JL[n])+fat*FJ.get(n,0))*s
    for n in M:
        if n.startswith("Shape"): continue
        K={0:27,1:5,2:3}[M[n]["kind"]]; ix=int(round(lv*(K-1)))
        P=thick*M[n]["keys"][ix][0]+(1-thick)*L[n]["keys"][ix][0]; N=thick*M[n]["keys"][ix][1]+(1-thick)*L[n]["keys"][ix][1]
        if n in F: P=P+fat*F[n][0]; N=N+fat*F[n][1]
        if n.endswith("Hand"):
            w=thick*np.array(JM[n[:-4]+"Wrist"])+(1-thick)*np.array(JL[n[:-4]+"Wrist"])+fat*FJ.get(n[:-4]+"Wrist",0)
            e=np.prod(s)**(1/3); P=w*s+(P-w)*e
        else: P=P*s; N=N/s
        N=N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
        R[n]=(P,N,M[n]["T"].astype(int))
    return R,J
def rb(a): a=np.asarray(a,float); return np.stack([-a[...,0],a[...,2],a[...,1]],-1)
def rot(axis,deg):
    a=np.array(axis,float); a/=np.linalg.norm(a); t=math.radians(deg); K=np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0]])
    return np.eye(3)+math.sin(t)*K+(1-math.cos(t))*K@K
def posed(R,J,up,fwd=0,twist=0):
    """Blender axes; both arms lifted `up` degrees out to the side then swung `fwd` forward about the shoulder"""
    o={}
    for n,(P,N,T) in R.items():
        p,q=rb(P),rb(N)
        for sd,sg in (("Left",1),("Right",-1)):
            if n.startswith(sd) and n[len(sd):] in ("UpperArm","LowerArm","Hand"):
                c=rb(J[sd+"Shoulder"]); Rm=rot((0,0,1),-sg*fwd)@rot((0,1,0),-sg*up)@rot((0,0,1),sg*twist)
                p=(p-c)@Rm.T+c; q=q@Rm.T
        o[n]=(p,q,T)
    return o
