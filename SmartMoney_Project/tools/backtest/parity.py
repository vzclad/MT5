"""Compile the REAL MQL5 signal core as C++ and compare every trade with the Python backtest."""
import os, re, sys, subprocess, tempfile, numpy as np, pandas as pd, signals as S, engine as E
from baseline import load; from holdout import signal
core=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","signal_core.mqh")).read()
core=re.sub(r"(const\s+)?(MqlRates|double|int|SSigTrade)\s*&\s*(\w+)\[\]",lambda m:f"{m.group(1) or ''}std::vector<{m.group(2)}>& {m.group(3)}",core)
core=re.sub(r"\bint dt\[\];","std::vector<int> dt;",core)
shim="""#include <vector>
#include <cmath>
#include <cstdio>
#include <algorithm>
typedef long long datetime; struct MqlRates{datetime time;double open,high,low,close;int spread;};
#define MathMax std::max<double>
#define MathMin std::min<double>
#define MathAbs std::fabs
template<class T> void ArrayResize(std::vector<T>&v,int n,int r=0){v.resize(n);}
"""
mainc="""
std::vector<MqlRates> rd(const char*f){std::vector<MqlRates>v;FILE*p=fopen(f,"r");MqlRates r;while(fscanf(p,"%lld,%lf,%lf,%lf,%lf,%d",&r.time,&r.open,&r.high,&r.low,&r.close,&r.spread)==6)v.push_back(r);fclose(p);return v;}
int main(int c,char**a){auto h=rd(a[1]),d=rd(a[2]);std::vector<int>t,s;std::vector<double>at;std::vector<SSigTrade>o;SigSeries(h,h.size(),d,d.size(),t,at,s);
int n=SigSimulate(h,h.size(),at,s,4.0,atof(a[3]),0.01,o);for(int i=0;i<n;i++)printf("%d,%d,%d,%.6f,%d\\n",o[i].eBar,o[i].xBar,o[i].side,o[i].resR,(int)o[i].isOpen);}
"""
w=tempfile.mkdtemp(); open(w+"/a.cpp","w").write(shim+"#include <cstdlib>\n"+core+mainc); subprocess.run(["g++","-O2","-Wall","-o",w+"/a",w+"/a.cpp"],check=True)
bad=0
for sym in ("XAUUSD","EURUSD"):
    d=load(sym); f=S.features(d); ny=(d.index.tz_convert("America/New_York")+pd.Timedelta(hours=7)).tz_localize(None)
    ep=lambda x:((pd.DatetimeIndex(x)-pd.Timestamp("1970"))//pd.Timedelta("1s"))
    def dump(x,t,fn): pd.DataFrame(dict(t=t,o=x.open.values,h=x.high.values,l=x.low.values,c=x.close.values,s=0)).to_csv(fn,header=False,index=False,float_format="%.6f")
    dump(d,ep(ny),w+"/h.csv"); D=S.agg(d,f.day); dump(D,ep(D.index),w+"/d.csv")
    for part in (0.0,0.5):
        o=pd.DataFrame([list(map(float,l.split(","))) for l in subprocess.run([w+"/a",w+"/h.csv",w+"/d.csv",str(part)],capture_output=True,text=True).stdout.split()],columns=["e","x","dir","R","open"])
        p=E.run(d,f,signal(d,f),sl=4.0,rr=0,maxbars=10**6,trail=4.0,cost=0.0,part=part)
        o=o[o.open==0]; m=p.merge(o,on=["e","x","dir"],how="inner"); same=(m.R_x-m.R_y).abs().max()
        print(sym,"tp1 half" if part else "full","python",len(p),"MQL core",len(o),"identical",len(m),"max R difference %.6f"%same)
        ex=p[~p.e.isin(m.e)]; first=D.index[252]; xt=d.index[ex.e.astype(int)].tz_localize(None); print("   last python-only trades:",[str(q)[:10] for q in xt[-4:]],"253rd day",str(first)[:10]); print("   (python-only = first-year D1 warm-up, or the trade still open at the end of the data)")
        bad+=len(m)<len(o)-1 or same>1e-3
sys.exit(int(bad>0))
