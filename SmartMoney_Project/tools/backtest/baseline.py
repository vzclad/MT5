"""How good is the PRESENT overall signal? python3 baseline.py XAUUSD"""
import os, sys, numpy as np, pandas as pd, signals as S, engine as E
DATA=os.environ["DATA_DIR"]
SPREAD={"XAUUSD":0.30,"XAGUSD":0.03,"EURUSD":0.00012,"GBPUSD":0.00016,"USDJPY":0.014}   # round trip incl. slippage
def load(sym):
    d=pd.read_csv(f"{DATA}/{sym}_H1.csv.gz",parse_dates=["time"]).set_index("time"); return d
if __name__=="__main__":
    sym=sys.argv[1]; d=load(sym); f=S.features(d); cost=np.maximum(SPREAD[sym], d.close.values*0.00012)
    gaps=d.index.to_series().diff().dt.total_seconds()/3600; print(sym,len(d),"gaps>80h:",int((gaps>80).sum()),"zero-range:",int((d.high==d.low).sum()))
    per={"2010-2018":("2010","2018"),"2019-2022":("2019","2022"),"2023-2026":("2023","2026")}
    sc=f.score; ov=np.where(sc>=.25,1,np.where(sc<=-.25,-1,0)); st=np.where(sc>=.5,1,np.where(sc<=-.5,-1,0))
    rng=np.random.default_rng(1)
    sig={"OVERALL buy/sell":S.onset(ov),"OVERALL strong":S.onset(st)}
    for k in ("proven","banks","smc","htf","flow"): sig["only "+k]=S.onset(f[k])
    sig["RANDOM"]=np.where(rng.random(len(d))<.03,rng.choice([-1,1],len(d)),0)
    sig["RANDOM long"]=np.where(rng.random(len(d))<.03,1,0)
    rows=[]
    for n,s in sig.items():
        t=E.run(d,f,s,sl=1.5,rr=1.5,cost=cost)
        for p,(a,b) in per.items(): rows.append(dict(signal=n,period=p,**E.stats(t[(t.t>=a)&(t.t<str(int(b)+1))])))
    print(pd.DataFrame(rows).set_index(["signal","period"]).to_string())
