"""ext.py <folder> <body> : how straight each arm is at its straightest raised moment, approved against muscle (1 = straight)"""
import sys, os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import fk, hands_place as h, numpy as np
row,x=sys.argv[1:3]; kg,st=map(int,x.split("_")); A="D:/ClaudeScratch/animconv/"
def rho(clip,J,play):
    at,rot=play; o={}
    for s in ("Left","Right"):
        r=np.linalg.norm(J[s+"Elbow"]-J[s+"Shoulder"])+np.linalg.norm(J[s+"Wrist"]-J[s+"Elbow"])
        o[s]=np.linalg.norm(at[s+"Wrist"]-at[s+"Shoulder"],axis=1)/r, np.einsum("nji,nj->ni",rot["UpperTorso"],at[s+"Wrist"]-at[s+"Shoulder"])[:,1]
    return o
for f in sorted(os.listdir(A+row+"/"+x)):
    if not f.endswith("rbxmx"): continue
    c=fk.read(A+row+"/"+x+"/"+f); a=fk.read(h.HERE+"/../../animations/"+f); m=rho(c,fk.joints(kg,st),fk.play(c,kg,st)); r=rho(a,h.REF,h.play_ref(a))
    bad=[]
    for s in m:
        rr=np.interp(c[0],a[0],r[s][0]); up=np.interp(c[0],a[0],r[s][1]); d=np.where(up>0.2,rr-m[s][0],0); i=d.argmax()
        if d[i]>.06: bad.append("%s t%.2f approved %.2f muscle %.2f"%(s,c[0][i],rr[i],m[s][0][i]))
    if bad: print(f[:-6],"|"," ; ".join(bad))
