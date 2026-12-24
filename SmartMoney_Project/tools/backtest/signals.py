"""Signals on H1 bars. Row i uses only data known at the CLOSE of bar i (no look-ahead)."""
import numpy as np, pandas as pd
from numba import njit

@njit(cache=True)
def structure(h, l, c, n):
    """BOS/CHoCH trend, same rules as ProcessStructure() / ComputeHTF()."""
    N = len(c); out = np.zeros(N); hP = lP = 0.0; hB = lB = True; tr = 0
    for b in range(N):
        p = b - n
        if p - n >= 0:
            ph = pl = True
            for k in range(1, n + 1):
                if h[p-k] >= h[p] or h[p+k] > h[p]: ph = False
                if l[p-k] <= l[p] or l[p+k] < l[p]: pl = False
            if ph: hP = h[p]; hB = False
            if pl: lP = l[p]; lB = False
        if not hB and c[b] > hP: tr = 1; hB = True
        if not lB and c[b] < lP: tr = -1; lB = True
        out[b] = tr
    return out

@njit(cache=True)
def turtle(h, l, c, slow, fast):
    N = len(c); out = np.zeros(N); st = 0
    for i in range(slow, N):
        hS = h[i-slow:i].max(); lS = l[i-slow:i].min(); hF = h[i-fast:i].max(); lF = l[i-fast:i].min()
        if st != 1 and c[i] > hS: st = 1
        elif st != -1 and c[i] < lS: st = -1
        elif st == 1 and c[i] < lF: st = 0
        elif st == -1 and c[i] > hF: st = 0
        out[i] = st
    return out

def atr(d, n=14):
    pc = d.close.shift()
    tr = pd.concat([d.high-d.low, (d.high-pc).abs(), (d.low-pc).abs()], axis=1).max(axis=1)
    return tr.ewm(alpha=1/n, adjust=False).mean()

def rsi(c, n=14):
    d = c.diff(); u = d.clip(lower=0).ewm(alpha=1/n, adjust=False).mean(); v = (-d).clip(lower=0).ewm(alpha=1/n, adjust=False).mean()
    return 100 - 100/(1 + u/v.replace(0, np.nan))

def agg(d, key):
    g = d.groupby(key)
    return pd.DataFrame({"open": g.open.first(), "high": g.high.max(), "low": g.low.min(), "close": g.close.last()})

def closed(series, key):
    """map a per-period series on the rows: value of the last COMPLETED period."""
    return key.map(series.shift(1)).to_numpy(float)

def features(d):
    """d: index = UTC time, columns open high low close volume."""
    f = pd.DataFrame(index=d.index)
    ny = d.index.tz_convert("America/New_York")
    day = pd.Series((ny + pd.Timedelta(hours=7)).tz_localize(None).normalize(), index=d.index)    # broker day ends 17:00 NY
    srvh = pd.Series((ny + pd.Timedelta(hours=7)).tz_localize(None), index=d.index)
    h4 = srvh.dt.floor("4h")
    D = agg(d, day); H4 = agg(d, h4)
    f["day"] = day; f["hour"] = ny.hour
    f["atr"] = atr(d)
    # --- daily trend family (last completed day)
    ts = sum(np.sign(D.close - D.close.shift(k)) for k in (21, 63, 126, 252))
    tsm = np.sign(ts)
    sma = np.sign(D.close - D.close.rolling(200).mean())
    tur = pd.Series(turtle(D.high.values, D.low.values, D.close.values, 55, 20), D.index)
    net = tsm.fillna(0) + sma.fillna(0) + tur
    f["proven"] = closed(pd.Series(np.where(net >= 2, 1, np.where(net <= -2, -1, 0)), D.index), day)
    f["ts4"] = closed(ts/4, day)
    e50, e200 = D.close.ewm(span=50, adjust=False).mean(), D.close.ewm(span=200, adjust=False).mean()
    don = np.sign(D.close - (D.high.rolling(55).max() + D.low.rolling(55).min())/2)
    s3 = np.sign(D.close - D.close.shift(252)) + np.sign(e50-e200) + don
    cta = pd.Series(np.where(s3 >= 2, 1, np.where(s3 <= -2, -1, 0)), D.index)
    f["cta"] = closed(cta, day)
    da = atr(D, 20); f["datr"] = closed(da, day)
    f["volpct"] = closed(da.rolling(252).rank(pct=True), day)
    f["dema20"] = closed(D.close.ewm(span=20, adjust=False).mean(), day)
    # --- structure
    f["smc"] = 0.0
    sw = structure(d.high.values, d.low.values, d.close.values, 10)
    it = structure(d.high.values, d.low.values, d.close.values, 3)
    f["smc"] = np.where((sw != 0) & ((it == sw) | (it == 0)), sw, 0); f["sw"] = sw; f["it"] = it
    f["htf"] = closed(pd.Series(structure(H4.high.values, H4.low.values, H4.close.values, 5), H4.index), h4)
    # --- order-flow proxy (window delta from close location x volume)
    rng = (d.high-d.low).replace(0, np.nan); clv = ((d.close-d.low)-(d.high-d.close))/rng
    dl = (clv.fillna(0)*d.volume).rolling(200).sum()/d.volume.rolling(200).sum().replace(0, np.nan)
    f["flow"] = np.where(dl > .05, 1, np.where(dl < -.05, -1, 0))
    # --- banks: D/W/M open, CTA, initial balance 08-09 NY, ADR exhaustion
    dO = d.open.groupby(day).transform("first")
    wO = d.open.groupby(day.dt.to_period("W")).transform("first"); mO = d.open.groupby(day.dt.to_period("M")).transform("first")
    op = np.where((d.close > dO) & (d.close > wO) & (d.close > mO), 1, np.where((d.close < dO) & (d.close < wO) & (d.close < mO), -1, 0))
    is8 = pd.Series(ny.hour == 8, index=d.index)
    ibh = d.high.where(is8).groupby(day).ffill(); ibl = d.low.where(is8).groupby(day).ffill()
    after = pd.Series((ny.hour >= 8) & (ny.hour < 17), index=d.index)
    ib = np.where(after & (d.close > ibh), 1, np.where(after & (d.close < ibl), -1, 0))
    dh = d.high.groupby(day).cummax(); dlw = d.low.groupby(day).cummin(); adr = closed((D.high-D.low).rolling(14).mean(), day)
    ex = (dh-dlw) >= adr
    af = np.where(ex & (d.close >= dlw+adr*0.9), -1, 0) + np.where(ex & (d.close <= dh-adr*0.9), 1, 0)
    b = op + f.cta.fillna(0) + ib + af
    f["banks"] = np.where(b >= 2, 1, np.where(b <= -2, -1, 0))
    # --- present OVERALL score (methods that can be rebuilt from prices)
    W = dict(proven=2.0, banks=1.0, smc=.5, htf=.5, flow=.5)
    f["score"] = sum(w*f[k].fillna(0) for k, w in W.items())/sum(W.values())
    # --- entry helpers
    f["ema20"] = d.close.ewm(span=20, adjust=False).mean(); f["ema50"] = d.close.ewm(span=50, adjust=False).mean()
    f["rsi"] = rsi(d.close); f["rsi2"] = rsi(d.close, 2)
    for n in (24, 55, 120): f[f"hh{n}"] = d.high.rolling(n).max().shift(); f[f"ll{n}"] = d.low.rolling(n).min().shift()
    return f

def onset(s):
    s = pd.Series(s).fillna(0); return np.where(s != s.shift().fillna(0), s, 0).astype(int)
