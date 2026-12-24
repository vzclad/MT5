"""FORWARD TEST of the frozen rule. Frozen before 2023+ was looked at:
   H1 close breaks the 55-bar high/low, in the direction of the D1 PROVEN trend; stop 4 ATR, trails 4 ATR.
   XAGUSD was not used anywhere in development, so its whole history is unseen."""
import numpy as np, pandas as pd, signals as S, engine as E
from concurrent.futures import ProcessPoolExecutor
from baseline import load, DATA; from search import setups, filters, cost, SWAP
K=4.0; SY=["XAUUSD","XAGUSD","EURUSD","GBPUSD","USDJPY"]
PER={"2010-2018 build":("2010","2019"),"2019-2022 check":("2019","2023"),"2023-2026 FORWARD":("2023","2027")}
def signal(d,f): q=setups(d,f)["breakout55"]; return np.where(q==f.proven.fillna(0).values,q,0)
def job(sym):
    d=load(sym); f=S.features(d); c=cost(sym,d); q=signal(d,f); R=[]; keep=None
    for nm,part,mult in (("FULL trail",0.,1),("TP1 half",.5,1),("FULL, cost x2",0.,2)):
        t=E.run(d,f,q,sl=K,rr=0,maxbars=1500,trail=K,cost=c*mult,swap=SWAP[sym],part=part)
        if nm=="FULL trail": keep=t.assign(sym=sym)
        for p,(u,v) in PER.items(): R.append(dict(sym=sym,ver=nm,per=p,**E.stats(t[(t.t>=u)&(t.t<v)])))
    # benchmark: random entry times in the SAME trend direction, same exits
    tr=f.proven.fillna(0).values; b={p:[] for p in PER}
    for s in range(200):
        g=np.random.default_rng(s); t=E.run(d,f,np.where(g.random(len(d))<.02,tr,0).astype(int),sl=K,rr=0,maxbars=1500,trail=K,cost=c,swap=SWAP[sym])
        for p,(u,v) in PER.items(): b[p].append(t[(t.t>=u)&(t.t<v)].R.mean())
    for p in PER: R.append(dict(sym=sym,ver="random, trend side",per=p,avgR=round(np.mean(b[p]),3),n=0))
    return pd.DataFrame(R),keep
if __name__=="__main__":
    with ProcessPoolExecutor(4) as ex: o=list(ex.map(job,SY))
    r=pd.concat([x[0] for x in o]); T=pd.concat([x[1] for x in o]); T.to_csv(f"{DATA}/trades.csv",index=False)
    print(r.set_index(["ver","sym","per"]).sort_index().to_string())
    for p,(u,v) in PER.items():
        x=T[(T.t>=u)&(T.t<v)]; wk=x.groupby(x.t.dt.strftime("%G-%V")).R.agg(["sum","count"]); g=np.random.default_rng(0)
        i=g.integers(0,len(wk),(4000,len(wk))); bs=wk["sum"].values[i].sum(1)/wk["count"].values[i].sum(1); print("ALL 5",p,E.stats(x),"95%% range of avgR: %.3f..%.3f"%tuple(np.percentile(bs,[2.5,97.5])))
    g=T[T.sym=="XAUUSD"]; print(g.groupby(g.t.dt.year).R.agg(["count","sum","mean",lambda z:(z>0).mean()]).round(2).T.to_string()); print("gold long/short fwd"); z=g[g.t>="2023"]; print(z.groupby("dir").R.agg(["count","sum","mean"]).round(2)); print("hold hours median",((g.tx-g.t).dt.total_seconds()/3600).median(),"trades/yr",len(g)/17)
