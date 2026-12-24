"""Plateau test of the chosen family (dev + val only) and a walk-forward ML filter."""
import numpy as np, pandas as pd, signals as S, engine as E
from concurrent.futures import ProcessPoolExecutor
from baseline import load; from search import setups, filters, cost, SWAP
SY=["XAUUSD","EURUSD","GBPUSD","USDJPY"]
def job(sym):
    d=load(sym); f=S.features(d); m=d.index<"2023"; d=d[m]; f=f[m]; c=cost(sym,d); st=setups(d,f); fl=filters(f); R=[]; T={}
    for sn in ("breakout24","breakout55","breakout120"):
        for fn in ("D1","TS","D1+H4"):
            q=np.where(st[sn]==fl[fn],st[sn],0)
            for k in (2,3,4,5,6,8):
                for part in (0.,1.,.5):
                    t=E.run(d,f,q,sl=k,rr=0,maxbars=1500,trail=k,cost=c,swap=SWAP[sym],part=part)
                    for p,(u,v) in {"dev":("2010","2019"),"val":("2019","2023")}.items(): R.append(dict(sym=sym,setup=sn,filt=fn,k=k,part=part,per=p,**E.stats(t[(t.t>=u)&(t.t<v)])))
    # ML pool: every breakout24 candidate, both directions, fixed exit; overlapping trades allowed so each candidate is labelled
    q=st["breakout24"]; ix=np.flatnonzero(q); ix=ix[(ix>6000)]; X=[]; y=[]
    a=f.atr.values; cl=d.close.values
    for i in ix:
        one=np.zeros(0)
        lo,hi=i,min(len(d),i+1500)
        z=E.sim(d.open.values[lo:hi],d.high.values[lo:hi],d.low.values[lo:hi],cl[lo:hi],a[lo:hi],np.r_[q[i],np.zeros(hi-lo-1,int)].astype(np.int64),4.0,0.0,1500,4.0,c[lo:hi]/2)
        if not z: continue
        s=q[i]; r=f.iloc[i]
        X.append([s*r.ts4,s*r.proven,s*r.cta,s*r.htf,s*r.smc,s*r.flow,s*r.banks,r.volpct,r.hour,s*(cl[i]-r.dema20)/r.datr,a[i]/r.datr,s*(cl[i]-r.ema50)/a[i],s*(r.rsi-50),s,(f.index[i]+pd.Timedelta(hours=int(z[0][1]-z[0][0])*1.5)).timestamp(),f.index[i].timestamp()]); y.append(z[0][3]-z[0][4])
    return pd.DataFrame(R),np.array(X,float),np.array(y)
if __name__=="__main__":
    with ProcessPoolExecutor(4) as ex: o=list(ex.map(job,SY))
    r=pd.concat([x[0] for x in o]); g=r.pivot_table(index=["setup","filt","k","part"],columns=["sym","per"],values="avgR")
    pos=(g>0).sum(axis=1); print("share of positive cells by k/part (8 cells each):"); print(pos.groupby(level=["k","part"]).mean().unstack().round(1).to_string())
    x=r[r.sym=="XAUUSD"]; print("\nGOLD mean over the 9 setup/filter versions"); print(x.groupby(["k","part","per"])[["n","win","avgR","PF","t"]].mean().unstack().round(2).to_string())
    from sklearn.ensemble import HistGradientBoostingClassifier as H, HistGradientBoostingRegressor
    from sklearn.linear_model import LogisticRegression; from sklearn.pipeline import make_pipeline; from sklearn.preprocessing import StandardScaler; from sklearn.metrics import roc_auc_score
    X=np.vstack([x[1] for x in o]); y=np.concatenate([x[2] for x in o]); X=np.nan_to_num(X); te,ts=X[:,14],X[:,15]; F=X[:,:14]; P={"gbm":np.full(len(y),np.nan),"logit":np.full(len(y),np.nan)}
    for yr in range(2014,2023):
        a,b=pd.Timestamp(f"{yr}",tz="UTC").timestamp(),pd.Timestamp(f"{yr+1}",tz="UTC").timestamp(); tr=te<a; tt=(ts>=a)&(ts<b)
        P["gbm"][tt]=H(max_depth=3,learning_rate=.03,max_iter=150,min_samples_leaf=100,random_state=0).fit(F[tr],y[tr]>0).predict_proba(F[tt])[:,1]
        P["logit"][tt]=make_pipeline(StandardScaler(),LogisticRegression(C=.05)).fit(F[tr],y[tr]>0).predict_proba(F[tt])[:,1]
    print("\nML filter, walk-forward 2014-2022, pooled")
    for n,p in P.items():
        o_=~np.isnan(p); print(n,"AUC %.3f"%roc_auc_score(y[o_]>0,p[o_]),"n",o_.sum()); print(pd.DataFrame(dict(q=pd.qcut(p[o_],5,labels=False),R=y[o_],w=y[o_]>0)).groupby("q").agg(R=("R","mean"),win=("w","mean")).round(3).T.to_string())
    tr=(F[:,0]>=.5)&(F[:,1]>0)&(ts>=pd.Timestamp("2014",tz="UTC").timestamp()); print("rule 'with D1 trend' same period: R %.3f win %.3f n %d"%(y[tr].mean(),(y[tr]>0).mean(),tr.sum()))
