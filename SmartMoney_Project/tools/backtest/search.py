"""Grid of rule families. Prints ONLY development (..2018) and validation (2019-2022). 2023+ stays locked (see holdout.py)."""
import sys, itertools, numpy as np, pandas as pd, signals as S, engine as E
from baseline import load, SPREAD
SWAP={"XAUUSD":0.00012,"XAGUSD":0.00015,"EURUSD":0.00003,"GBPUSD":0.00003,"USDJPY":0.00003}
def setups(d,f):
    c,h,l,o=d.close,d.high,d.low,d.open; out={}
    pc=c.shift()
    two=lambda up,dn: np.where(up.fillna(False),1,np.where(dn.fillna(False),-1,0))
    for n in (24,55,120): out[f"breakout{n}"]=two((c>f[f"hh{n}"])&(pc<=f[f"hh{n}"].shift()),(c<f[f"ll{n}"])&(pc>=f[f"ll{n}"].shift()))
    for n in (24,120): out[f"sweep{n}"]=two((l<f[f"ll{n}"])&(c>f[f"ll{n}"]),(h>f[f"hh{n}"])&(c<f[f"hh{n}"]))
    out["pull_rsi2"]=two((f.rsi2<10)&(f.rsi2.shift()>=10),(f.rsi2>90)&(f.rsi2.shift()<=90))
    lo=f.rsi.rolling(12).min(); hi=f.rsi.rolling(12).max()
    out["pull_resume"]=two((lo<40)&(c>f.ema20)&(pc<=f.ema20.shift()),(hi>60)&(c<f.ema20)&(pc>=f.ema20.shift()))
    out["pull_ema50"]=two((l<f.ema50)&(c>f.ema50)&(c>o)&(f.ema20>f.ema50),(h>f.ema50)&(c<f.ema50)&(c<o)&(f.ema20<f.ema50))
    day=f.day; hr=f.hour; asia=pd.Series(((hr>=18)|(hr<2)).values,index=d.index)
    ah=h.where(asia).groupby(day).cummax().groupby(day).ffill(); al=l.where(asia).groupby(day).cummin().groupby(day).ffill()
    lon=pd.Series(((hr>=2)&(hr<8)).values,index=d.index)
    out["asia_break"]=two(lon&(c>ah)&(pc<=ah.shift()),lon&(c<al)&(pc>=al.shift()))
    is8=pd.Series((hr==8).values,index=d.index); ih=h.where(is8).groupby(day).ffill(); il=l.where(is8).groupby(day).ffill()
    ny=pd.Series(((hr>8)&(hr<14)).values,index=d.index)
    out["ny_break"]=two(ny&(c>ih)&(pc<=ih.shift()),ny&(c<il)&(pc>=il.shift()))
    out["bos_swing"]=np.where(f.sw!=f.sw.shift(),f.sw,0)
    for H in (2,8,18): 
        z=pd.Series((hr==H).values,index=d.index); out[f"clock{H}"]=np.where(z,1,0)*np.where(f.ts4.fillna(0)>=0,1,-1)
    return {k:np.nan_to_num(np.asarray(v,float)).astype(int) for k,v in out.items()}
def filters(f):
    p=f.proven.fillna(0).values; h4=f.htf.fillna(0).values; t=np.sign(f.ts4.fillna(0).values)
    return {"none":None,"D1":p,"H4":h4,"D1+H4":np.where(p==h4,p,0),"TS":t}
EXITS={"sl1.5 tp1.5":(1.5,1.0,48,0),"sl1.5 tp2.25":(1.5,1.5,72,0),"sl2 tp6":(2,3.0,240,0),"sl3 tp3":(3,1.0,120,0),"sl4 tp8":(4,2.0,480,0),"sl3 trail3":(3,0,480,3.0),"sl6 trail6":(6,0,1500,6.0)}
def cost(sym,d): return np.maximum(SPREAD[sym],d.close.values*0.00012)
def evaluate(sym,a,b):
    d=load(sym); f=S.features(d); m=(d.index>="2008")&(d.index<b); d=d[m]; f=f[m]; c=cost(sym,d); rows=[]
    st=setups(d,f); fl=filters(f)
    for (sn,s),(fn,g),(en,x) in itertools.product(st.items(),fl.items(),EXITS.items()):
        q=s if g is None else np.where(s==g,s,0)
        t=E.run(d,f,q,sl=x[0],rr=x[1],maxbars=x[2],trail=x[3],cost=c,swap=SWAP[sym])
        if len(t)==0: continue
        for p,(u,v) in {"dev":("2010","2019"),"val":("2019","2023")}.items():
            if v>b: continue
            rows.append(dict(sym=sym,setup=sn,filt=fn,exit=en,per=p,**E.stats(t[(t.t>=u)&(t.t<v)])))
    return pd.DataFrame(rows)
if __name__=="__main__":
    from concurrent.futures import ProcessPoolExecutor
    from baseline import DATA
    syms=sys.argv[1:]
    with ProcessPoolExecutor(4) as ex: r=pd.concat(ex.map(evaluate,syms,["2010"]*len(syms),["2023"]*len(syms)))
    r.to_csv(f"{DATA}/grid.csv",index=False); print(len(r)//2,"tests")
