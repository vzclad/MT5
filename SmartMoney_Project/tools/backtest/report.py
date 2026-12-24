import pandas as pd,os
r=pd.read_csv(os.environ["DATA_DIR"]+"/grid.csv"); k=["setup","filt","exit"]
p=r.pivot_table(index=["sym"]+k,columns="per",values=["n","win","avgR","PF","t"]); p.columns=[a+"_"+b for a,b in p.columns]
g=p.loc["XAUUSD"]; g=g[(g.n_dev>=100)]
print("gold tests",len(g)," dev t>2:",(g.t_dev>2).sum()," of these val avgR>0:",((g.t_dev>2)&(g.avgR_val>0)).sum()); print("corr dev/val avgR",g.avgR_dev.corr(g.avgR_val).round(2))
print(g.sort_values("t_dev",ascending=False).head(20).round(2).to_string())
a=p.groupby(level=k)[["avgR_dev","avgR_val"]].mean(); a["pos"]=(p[["avgR_dev","avgR_val"]]>0).sum(axis=1).groupby(level=k).sum()
print(a.sort_values(["pos","avgR_dev"],ascending=False).head(15).round(3).to_string())
for c in ("setup","filt","exit"): print(g.groupby(c)[["avgR_dev","avgR_val"]].mean().round(3).to_string())
