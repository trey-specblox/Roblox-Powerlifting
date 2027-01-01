"""1,000 pretend players on the game's real numbers (2027-01-01). What they DO is assumed (see TYPES); what things cost, pay and take is the game's.
python sim_players.py [how picky, 1] [seed] [log.csv]"""
import random, sys, math
from collections import Counter, defaultdict
MODE = sys.argv[1] if len(sys.argv) > 1 else ""
SEED = int(sys.argv[2]) if len(sys.argv) > 2 else 7
PICKY = float(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1] else 1  # how easily they are bored (1 = my guess)
random.seed(SEED)
DAYS = 30
CRATE, CELEB, COACH, STEAK, MEAL = 5000, 5000, 280000, 250, 500
MEET_MIN = 6.5                       # measured in Studio: a whole Local meet, start to podium
ODDS = [("Common",.60),("Uncommon",.25),("Rare",.10),("Epic",.04),("Legendary",.01)]  # GearStatsConfig; one look each, two Epic belts: 21 in all
CAL = {1:1500,3:2500,5:4000,7:5000,8:3000,11:4500,14:6000,15:5000,19:7000,22:8000,26:10000,28:10000,30:20000}
CALCRATE = {4,10,14,18,21,24,28}
RANKS=[0,12.5,13,13.5,14,14.5,15,16,17,18,19.5,21,22.5,24,26,28,30,32.5,34.5,37,40,42.5,45.5,48.5,51.5,55,58.5,61.5,65,68.5,72,75.5,79,82.5,86,89.5,92.5,95.5,98.5,101.5]
REF = {"S":294.3,"B":202.0,"D":334.4}  # 59 kg class
# ASSUMED behaviour: share, patience (boredom they bear), minutes they came for, chance to come back tomorrow if happy, skill (good lift), wants
TYPES = {
 "looks around":   dict(share=.45, patience=.8, mins=(4,18),  back=.14, skill=.72, love=dict(meet=1,rack=1.2,walk=1.6,shop=1,social=1,jobs=.5,cook=.5)),
 "collector":      dict(share=.20, patience=1.2,mins=(15,50), back=.38, skill=.78, love=dict(meet=1.1,rack=.8,walk=.6,shop=2,social=.6,jobs=.9,cook=.6)),
 "competitor":     dict(share=.17, patience=1.5,mins=(20,80), back=.45, skill=.86, love=dict(meet=2,rack=1.1,walk=.3,shop=.8,social=.3,jobs=.8,cook=.9)),
 "hangs out":      dict(share=.13, patience=1.0,mins=(10,45), back=.30, skill=.74, love=dict(meet=.6,rack=.8,walk=1.2,shop=1,social=2.2,jobs=.5,cook=.5)),
 "trains for hours":dict(share=.05,patience=3.0,mins=(60,240),back=.60, skill=.84, love=dict(meet=1.2,rack=2.4,walk=.2,shop=.6,social=.2,jobs=1,cook=1.4)),
}
# ASSUMED: how much fun a first go is (0-1) and how fast it wears off per repeat in one session; one good sleep restores most of it
FUN = dict(tutorial=(.62,.0), rack=(.50,.17), meet=(.95,.13), state=(1.0,.10), shop=(.85,.07), walk=(.50,.30), social=(.55,.15), jobs=(.45,.22), cook=(.35,.30), wheel=(.80,.05), cardio=(.35,.30), cow=(.5,.25))
def hill(p): return 1/(1+(p/.75)**5)
class P:
    def __init__(s,i,t):
        s.i,s.t,s.k=i,t,TYPES[t]; s.coins=0; s.cn=dict(S=25.,B=25.,D=25.); s.days=dict(S=3.,B=3.,D=3.); s.best=0; s.rank=0
        s.points=0; s.freecrates=0; s.owned=Counter(); s.meets=0; s.state=0; s.stateTop=0; s.coach=None; s.coachDay=None; s.tut=0; s.tutdone=False; s.playdays=0; s.total=0; s.sess=[]
        s.firstrare=None; s.left=None; s.lastday=0; s.nothing=0; s.forged=0
BUY=Counter(); SPENT=Counter(); TIME=Counter(); TIMEBY=defaultdict(Counter); QUIT=Counter(); QUITMIN=[]; BORE=Counter(); COUNT=Counter(); DAYMEETS=[]
LOG=[]
def act(p,c,name,mins):
    f,w=FUN[name]; n=c["n"][name]; c["n"][name]+=1
    love=p.k["love"].get(name if name not in("state","cardio","cow","wheel") else {"state":"meet","cardio":"walk","cow":"walk","wheel":"shop"}[name],1)
    joy=f*min(love,1.5)**.5*math.exp(-w*n)*random.uniform(.8,1.2)
    c["left"]-=mins; c["t"]+=mins; TIME[name]+=mins; TIMEBY[p.t][name]+=mins; COUNT[name]+=1
    dull=max(0,.45-joy)*mins          # minutes of "meh"
    BORE[name]+=dull; c["bore"]=max(0,c["bore"]+dull-max(0,joy-.45)*mins*.6)
    LOG.append((p.i,p.t,c["day"],round(c["t"]),name,round(mins,1),round(p.coins)))
    if c["bore"]*PICKY>1.6*p.k["patience"]: c["why"]=name; return False
    return c["left"]>0
def crate(p,free=False,what="gear crate"):
    if not free: p.coins-=CRATE; SPENT[what]+=CRATE
    BUY[what+(" (free)" if free else "")]+=1
    r=random.random(); a=0
    for n,o in ODDS:
        a+=o
        if r<a: break
    slot=random.randint(1,4)*100; slot+=random.randint(0,1) if (n=="Epic" and slot==100) else 0
    dup=p.owned[(n,slot)]>0; p.owned[(n,slot)]+=1; COUNT["crate "+n]+=1; COUNT["dup" if dup else "new"]+=1
    return dup,n
def train(p,lift,mins,ev):
    x=p.cn[lift]; p.cn[lift]+=REF[lift]*.00482389*ev*hill(x/REF[lift])
def meet(p,c,solo,first=False,state=False):
    good=0; total=0
    for l in "SBD":
        daily=2*.00482389*(4/3)*hill(p.cn[l]/REF[l])*REF[l]; best=p.cn[l]; okd=0
        for a in range(3):
            if random.random()<p.k["skill"]-(0.10 if state else 0): good+=1; okd=1; use=min(p.days[l],1.4); best+=use*daily; p.days[l]-=use
        p.cn[l]=best; total+=best*1.03 if okd else 0
    place=1 if first else (random.choice([1,1,2,3,4]) if solo else random.choice([1,2,3,4,5,6])); mult=3 if state else (2 if random.random()<.25 else 1)
    pay=5000+{1:2000,2:1300,3:700}.get(place,0)+(2000 if good==9 else 0); pay*=mult; p.coins+=pay; p.meets+=1
    if first: p.coins+=2000
    if not state: p.points+=(1+{1:3,2:2,3:1}.get(place,0)+(good==9)) if not solo else 1
    else:
        p.state+=1
        if place==1 or (not solo and place<=3): p.stateTop+=1
    # rank-ups (GL points of a 59 kg lifter: about total x 0.149 at this size)
    gl=total*.1655; r=sum(1 for q in RANKS if gl>=q)
    while p.rank<r: p.rank+=1; p.coins+=500+100*(p.rank-1); p.freecrates+=1; COUNT["rank up"]+=1
    return place
def session(p,day,alone):
    p.playdays+=1; p.lastday=day
    c=dict(n=Counter(),left=random.uniform(*p.k["mins"]),t=0,bore=0,why="had to go",day=day)
    for l in "SBD": p.days[l]=min(3,p.days[l]+(1 if day>1 else 0))
    d=p.playdays
    if d in CAL: p.coins+=CAL[d]
    if d in CALCRATE: p.freecrates+=1
    ok=True; meets=0; paid=set(); need=10 if p.state==0 else 25
    # the tutorial: nine steps, about 13 minutes with the first meet in it
    steps=[("wakes up",1.2,2000),("first rack",2.3,1000),("stats",.8,1000),("free crate",1.0,0),("W Chews",1.6,0),("first meet",5.0,0),("first job",1.6,5000),("coaches",1.0,1000)]
    while ok and p.tut<len(steps):
        n,m,pay=steps[p.tut]
        if random.random()<(.07 if p.t=="looks around" else .02) : ok=False; c["why"]="tutorial: "+n; c["t"]+=m*.5; break
        ok=act(p,c,"tutorial",m); p.tut+=1; p.coins+=pay
        if n=="free crate": crate(p,True)
        if n=="first meet": meet(p,c,True,first=True); TIME["tutorial"]-=0
        if not ok and c["left"]<=0 and p.tut<6: c["left"]+=random.uniform(0,4); ok=c["left"]>0  # most finish what they started
    ev=0
    while ok:
        for lim,g in((5,1),(10,0),(15,1),(30,0),(60,4)):
            if c["t"]>=lim and lim not in paid:
                paid.add(lim)
                if g and random.random()<.4: p.coins+=1100*g
        if p.freecrates: p.freecrates-=1; dup,_=crate(p,True); ok=act(p,c,"shop",.8); continue
        w=dict(p.k["love"]); opts={}
        opts["meet"]=w["meet"]*1.5*math.exp(-.25*c["n"]["meet"]); opts["rack"]=w["rack"]*math.exp(-.25*c["n"]["rack"])*(1.2 if ev<2 else .5)
        opts["walk"]=w["walk"]*.5*math.exp(-.6*c["n"]["walk"]); opts["social"]=w["social"]*(.25 if alone else .7)*math.exp(-.3*c["n"]["social"])
        opts["jobs"]=w["jobs"]*.5 if c["n"]["jobs"]<4 else 0; opts["cook"]=w["cook"]*.35 if c["n"]["cook"]<2 and p.coins>1500 else 0
        opts["cow"]=.25 if c["n"]["cow"]<3 else 0; opts["cardio"]=.12
        opts["wheel"]=.8 if c["n"]["wheel"]<1+c["n"]["cow"]//2 and (c["n"]["wheel"]==0) else 0
        saving = p.t in("competitor","trains for hours") and p.coach is None and p.meets>12
        opts["shop"]=w["shop"]*1.3 if p.coins>=CRATE and not saving else 0
        if p.points>=10: opts["state"]=w["meet"]*1.2*math.exp(-.35*c["n"]["state"])
        a=random.choices(list(opts),list(opts.values()))[0]
        if a=="rack":
            m=random.uniform(2,6) if p.t!="trains for hours" else random.uniform(8,30); l=random.choice("SBD"); e=m/60*1.4; ev+=e; train(p,l,m,e); ok=act(p,c,a,m)
        elif a=="meet": meet(p,c,alone); meets+=1; ok=act(p,c,a,MEET_MIN if not alone else MEET_MIN-.8)
        elif a=="state": meet(p,c,alone,state=True); ok=act(p,c,a,12+random.uniform(0,5)); COUNT["state meets"]+=1
        elif a=="shop":
            ok=act(p,c,a,1.0)
            n=min(int(p.coins//CRATE),random.choice([1,1,2,3]))
            for _ in range(n):
                if random.random()<.18: p.coins-=CELEB; SPENT["celebration crate"]+=CELEB; BUY["celebration crate"]+=1
                else:
                    dup,_=crate(p)
                    if dup: c["bore"]+=.15*PICKY; p.coins+=500  # the same look again: scrapped
        elif a=="cook":
            if random.random()<.7: n=random.choice([4,8,20]); q=min(n,int(p.coins//STEAK)); p.coins-=q*STEAK; BUY["steaks"]+=q; SPENT["steaks"]+=q*STEAK
            else: p.coins-=MEAL; BUY["meet meal"]+=1; SPENT["meet meal"]+=MEAL
            ok=act(p,c,a,1.5)
        else: ok=act(p,c,a,{"walk":2.5,"social":4,"jobs":3.2,"wheel":.8,"cardio":3,"cow":1.5}[a]*random.uniform(.7,1.3))
        if p.coach is None and p.coins>=COACH:
            p.coins-=COACH; SPENT["lift coach"]+=COACH; BUY["lift coach"]+=1
            if random.random()<p.k["skill"]: p.coach=1; p.coachDay=day
    p.total+=c["t"]; p.sess.append(c["t"]); DAYMEETS.append(meets)
    if c["left"]>0: QUIT[c["why"]]+=1
    else: QUIT["had to go"]+=1
    happy=1-min(1,c["bore"]/(1.6*p.k["patience"]))*.55
    goal=1.0
    if p.tut>=5: goal+=.15
    if p.coach or p.stateTop: goal+=.1
    streak=min(.25,.05*p.playdays)
    return min(.95,(p.k["back"]+streak)*(.6+.6*happy)*goal)
def run():
    ps=[]; names=list(TYPES)
    for i in range(1000): ps.append(P(i,random.choices(names,[TYPES[n]["share"] for n in names])[0]))
    today=list(ps); active=Counter()
    for day in range(1,DAYS+1):
        nxt=[]
        for p in today:
            active[day]+=1; b=session(p,day,alone=random.random()<.7)
            if p.k["back"]*3+.2>random.random() and random.random()<b**.8: nxt.append(p)
            else: p.left=day
        today=nxt
    return ps,active
ps,active=run()
import statistics as st
al=[x for p in ps for x in p.sess]
print("PICKY",PICKY,"| sessions",len(al),"| average session %.1f min, median %.1f, first session %.1f"%(st.mean(al),st.median(al),st.mean([p.sess[0] for p in ps])))
for t in TYPES:
    q=[p for p in ps if p.t==t]; print("  %-17s %3d players, session %5.1f min, days played %.1f, total %.0f min"%(t,len(q),st.mean([x for p in q for x in p.sess]),st.mean([p.playdays for p in q]),st.mean([p.total for p in q])))
print("still playing: day 2 %.1f%%, day 7 %.1f%%, day 30 %.1f%%"%tuple(active[d]/10 for d in(2,7,30)))
print("tutorial finished %.0f%%"%(sum(p.tut>=8 for p in ps)/10), "| no meet after the tutorial's %.0f%%"%(sum(p.meets<=1 for p in ps)/10))
T=sum(TIME.values()); print("TIME", ", ".join("%s %.0f%%"%(k,v/T*100) for k,v in TIME.most_common()))
print("BUYS",BUY.most_common()); print("SPENT",[(k,f"{v:,}") for k,v in SPENT.most_common()])
S=sum(QUIT.values()); print("ENDED BECAUSE",[(k,"%.0f%%"%(v/S*100)) for k,v in QUIT.most_common(12)])
print("BORED MIN PER GO",[(k,round(v/COUNT[k],2)) for k,v in BORE.most_common()])
print("crates: new %d same %d | by rarity %s"%(COUNT["new"],COUNT["dup"],{k[6:]:v for k,v in COUNT.items() if k.startswith("crate ")}))
print("State meets",COUNT["state meets"],"players who ever lifted at State",sum(p.state>0 for p in ps),"| meets a coach took",[p.meets for p in ps if p.coach][:12],"coaches",sum(p.coach is not None for p in ps))
print("10 State top places (a Nationals spot):",sum(p.stateTop>=10 for p in ps))

dist=sorted(p.meets for p in ps if p.tutdone or p.tut>=8); print("meets in the month, of those who finished the tutorial: median",dist[len(dist)//2],"| gear pieces opened by the 100 who play most:",round(sum(sorted((sum(p.owned.values()) for p in ps),reverse=True)[:100])/100),"of them different",round(sum(len(p.owned) for p in sorted(ps,key=lambda p:-sum(p.owned.values()))[:100])/100,1))
h=Counter(min(int(p.total//5)*5,60) for p in ps); print("gone for good after (minutes in all):",sorted(h.items()))
if len(sys.argv)>3:
    import csv
    w=csv.writer(open(sys.argv[3],"w",newline="",encoding="utf8")); w.writerow(["player","type","day","minute","did","minutes","coins"]); w.writerows(LOG)
    w=csv.writer(open(sys.argv[3].replace(".csv","_players.csv"),"w",newline="",encoding="utf8")); w.writerow(["player","type","days played","minutes","meets","state meets","crates","different looks","coach","last day","squat","bench","deadlift"]); w.writerows([[p.i,p.t,p.playdays,round(p.total),p.meets,p.state,sum(p.owned.values()),len(p.owned),p.coachDay or "",p.lastday]+[round(v,1) for v in p.cn.values()] for p in ps])
