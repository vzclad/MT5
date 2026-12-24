"""Download HistData.com M1 bars (EST without DST), build H1 (UTC) -> DATA_DIR/<SYM>_H1.csv.gz
   usage: python3 fetch.py XAUUSD EURUSD ..."""
import os, re, sys, io, time, zipfile, urllib.request, urllib.parse, datetime as dt, concurrent.futures as cf, pandas as pd
DATA=os.environ.get("DATA_DIR", os.path.expanduser("~/mt5_data")); FROM=int(os.environ.get("FROM_YEAR","2009"))
B="https://www.histdata.com"
def one(sym,y,m=None):
    fn=f"{DATA}/raw/{sym}_{y}{'' if m is None else '%02d'%m}.zip"
    if not os.path.exists(fn):
        ref=f"{B}/download-free-forex-historical-data/?/ascii/1-minute-bar-quotes/{sym.lower()}/{y}"+("" if m is None else f"/{m}")
        for k in range(3):
            try:
                h={"User-Agent":"Mozilla/5.0","Referer":ref}
                pg=urllib.request.urlopen(urllib.request.Request(ref,headers=h),timeout=30).read().decode("utf8","ignore")
                g=lambda i:re.search(r'id="%s" value="([^"]*)"'%i,pg).group(1)
                q=urllib.parse.urlencode(dict(tk=g("tk"),date=g("date"),datemonth=g("datemonth"),platform=g("platform"),timeframe=g("timeframe"),fxpair=g("fxpair"))).encode()
                z=urllib.request.urlopen(urllib.request.Request(B+"/get.php",data=q,headers=h),timeout=60).read()
                if z[:2]==b"PK": open(fn,"wb").write(z); break
            except Exception as e: err=e
            time.sleep(2*(k+1))
        else: print("MISSING",sym,y,m or "",flush=True); return None
    z=zipfile.ZipFile(fn); n=[x for x in z.namelist() if x.lower().endswith(".csv")][0]
    d=pd.read_csv(io.BytesIO(z.read(n)),sep=";",header=None,names=["t","open","high","low","close","v"])
    d["t"]=pd.to_datetime(d.t,format="%Y%m%d %H%M%S").dt.tz_localize("Etc/GMT+5").dt.tz_convert("UTC")
    return d.set_index("t")
if __name__=="__main__":
    os.makedirs(DATA+"/raw",exist_ok=True); now=dt.datetime.now(dt.timezone.utc)
    for sym in sys.argv[1:]:
        jobs=[(sym,y) for y in range(FROM,now.year)]+[(sym,now.year,m) for m in range(1,now.month+1)]
        with cf.ThreadPoolExecutor(2) as ex: parts=[p for p in ex.map(lambda a:one(*a),jobs) if p is not None]
        d=pd.concat(parts).sort_index(); d=d[~d.index.duplicated()]
        g=d.resample("1h"); h=pd.DataFrame({"open":g.open.first(),"high":g.high.max(),"low":g.low.min(),"close":g.close.last(),"volume":g.open.count()}).dropna()
        h.to_csv(f"{DATA}/{sym}_H1.csv.gz",index_label="time"); print(sym,len(h),h.index[0],h.index[-1],flush=True)
