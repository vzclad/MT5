"""Null test: on a pure random walk every signal must earn ~0 R. Also checks for look-ahead."""
import sys, numpy as np, pandas as pd, signals as S, engine as E
def walk(seed, steps):
    g=np.random.default_rng(seed); ix=pd.date_range("2015-01-01","2022-01-01",freq="h",tz="UTC"); ix=ix[(ix.dayofweek<5)]
    st=g.standard_normal((len(ix),steps))*0.0018/np.sqrt(steps); p=1500*np.exp(np.cumsum(st.ravel())).reshape(len(ix),steps)
    o=np.r_[1500,p[:-1,-1]]
    return pd.DataFrame(dict(open=o,high=np.maximum(p.max(1),o),low=np.minimum(p.min(1),o),close=p[:,-1],volume=g.integers(500,1500,len(ix)).astype(float)),index=ix)
for steps in (12,300):
    a,b=[],[]
    for seed in range(20):
        d=walk(seed,steps); f=S.features(d)
        if seed==0 and steps==12:
            cut=30000; f2=S.features(d.iloc[:cut]); num=f.select_dtypes("number").columns
            print("look-ahead columns:",[k for k in num if not np.allclose(f[k].iloc[:cut].astype(float),f2[k].astype(float),equal_nan=True)])
        sc=f.score; a.append(E.stats(E.run(d,f,S.onset(np.where(sc>=.25,1,np.where(sc<=-.25,-1,0))),cost=0.0)))
        rnd=np.where(np.random.default_rng(seed+99).random(len(d))<.03,np.random.default_rng(seed+7).choice([-1,1],len(d)),0)
        b.append(E.stats(E.run(d,f,rnd,cost=0.0)))
    for n,x in (("score",a),("random",b)):
        x=pd.DataFrame(x); print(f"steps/bar={steps:3d} {n:6s} trades={x.n.sum()} avgR={x.avgR.mean():+.4f} +/- {x.avgR.std()/len(x)**.5:.4f} win={x.win.mean():.1f}")
