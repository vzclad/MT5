import os, numpy as np, pandas as pd, matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
import signals as S, engine as E; from baseline import load, SPREAD; from holdout import signal, cost, SWAP
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","..","docs","backtest"); G,Rd,N="#00a878","#e13c3c","#8a8f99"
d=load("XAUUSD"); f=S.features(d); c=cost("XAUUSD",d); kw=dict(sl=4.,rr=0,maxbars=1500,trail=4.,cost=c,swap=SWAP["XAUUSD"])
t=E.run(d,f,signal(d,f),**kw); sc=f.score; old=E.run(d,f,S.onset(np.where(sc>=.25,1,np.where(sc<=-.25,-1,0))),sl=1.5,rr=1.5,cost=c)
fig,a=plt.subplots(figsize=(10,4.6)); 
for x,l,k in ((t,"New signal",G),(old,"Old OVERALL signal",Rd)):
    x=x[x.t>="2010"]; a.plot(x.tx,x.R.cumsum(),color=k,lw=2); a.annotate(l,(x.tx.iloc[-1],x.R.sum()),xytext=(6,0),textcoords="offset points",color=k,va="center",weight="bold")
a.axvspan(pd.Timestamp("2023",tz="UTC"),pd.Timestamp("2026-11-14",tz="UTC"),color="#3b82f6",alpha=.09); a.text(pd.Timestamp("2023-02",tz="UTC"),a.get_ylim()[1]*.93,"forward test",color="#2563eb",va="top")
a.axhline(0,color=N,lw=.8); a.set_ylabel("Total result (R = risk per trade)"); a.set_title("Gold H1, after spread and slippage",loc="left"); a.spines[["top","right"]].set_visible(False); a.set_xlim(right=pd.Timestamp("2029-06",tz="UTC")); fig.tight_layout(); fig.savefig(OUT+"/equity.png",dpi=170)
# chart preview
u,v="2026-01-05","2026-02-12"; w=d[u:v]; ix={x:i for i,x in enumerate(w.index)}; q=t[(t.t>=u)&(t.tx<=v)]
fig,a=plt.subplots(figsize=(12,6)); fig.patch.set_facecolor("#10141c"); a.set_facecolor("#10141c"); up=w.close>=w.open; X=np.arange(len(w))
a.vlines(X,w.low,w.high,color=np.where(up,"#5b8f86","#8f5b5b"),lw=.7); a.vlines(X,w.open,w.close,color=np.where(up,"#5b8f86","#8f5b5b"),lw=2)
for r in q.itertuples():
    e,x=ix[r.t],ix[r.tx]; at=f.atr[w.index[e-1]]; k=G if r.dir>0 else Rd; pin=w.open.iloc[e]; po=pin+r.dir*r.gross*4*at; rc=G if r.R>0 else "#b0b0b0"
    y=(w.low.iloc[e]-.6*at) if r.dir>0 else (w.high.iloc[e]+.6*at); a.text(e,y,"▲ BUY" if r.dir>0 else "▼ SELL",color=k,ha="center",va="top" if r.dir>0 else "bottom",weight="bold",size=11,bbox=dict(fc="#10141c",ec="none",pad=1),zorder=5)
    a.plot([e,x],[pin,po],color=rc,ls=":",lw=1.6); a.text(x+3,po,f"EXIT {r.R:+.1f}R",color=rc,size=9,va="center",weight="bold")
st=max(1,len(w)//7); a.set_xticks(X[::st],[z.strftime("%d %b") for z in w.index[::st]],color="#aab"); a.tick_params(colors="#aab"); [s.set_color("#333a48") for s in a.spines.values()]; a.set_title("Example: gold H1, Jan-Feb 2026 (drawn in Python, not an MT5 screenshot)",color="#ccd",loc="left"); fig.tight_layout(); fig.savefig(OUT+"/preview.png",dpi=150)
print(q[["t","tx","dir","R"]].round(2).to_string()); print("old",E.stats(old[old.t>="2010"])); print("new",E.stats(t[t.t>="2010"])); print("losing streak",max(len(s) for s in "".join("L" if r<0 else "W" for r in t.R).split("W")))
