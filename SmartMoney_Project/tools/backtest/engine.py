"""Bar simulator: signal on bar i -> entry at open of i+1. If SL and TP fall in one bar the SL counts."""
import numpy as np, pandas as pd
from numba import njit

@njit(cache=True)
def sim(o, h, l, c, atr, sig, sl_k, rr, maxbars, trail_k, half_cost, part=0.0):
    N = len(c); out = []; i = 0
    while i < N-2:
        s = sig[i]
        if s == 0 or not atr[i] > 0: i += 1; continue
        e = i+1; r = sl_k*atr[i]; px = o[e]; stop = px - s*r; tgt = px + s*rr*r if rr > 0 else np.nan
        best = px; res = np.nan; x = e; bank = 0.0; w = 1.0
        for j in range(e, min(N, e+maxbars)):
            x = j
            if s > 0:
                if l[j] <= stop: res = (min(stop, o[j]) - px)/r; break
                if rr > 0 and h[j] >= tgt: res = (max(tgt, o[j]) - px)/r; break
            else:
                if h[j] >= stop: res = (px - max(stop, o[j]))/r; break
                if rr > 0 and l[j] <= tgt: res = (px - min(tgt, o[j]))/r; break
            if part > 0 and w == 1.0 and ((s > 0 and h[j] >= px+part*r) or (s < 0 and l[j] <= px-part*r)):
                bank = 0.5*part; w = 0.5                      # half closed at +part R
            if trail_k > 0:
                if s > 0: best = max(best, h[j]); stop = max(stop, best - trail_k*atr[i])
                else:     best = min(best, l[j]); stop = min(stop, best + trail_k*atr[i])
        if np.isnan(res): res = s*(c[x]-px)/r
        res = bank + w*res
        out.append((float(e), float(x), float(s), res, 2*half_cost[e]/r))
        i = x
        if x == e: i = e
    return out

def run(d, f, sig, sl=1.5, rr=1.5, maxbars=120, trail=0.0, cost=None, swap=0.0, part=0.0):
    """cost: full round-trip cost in price units (array or number); swap: price fraction per night, always paid"""
    hc = np.broadcast_to(np.asarray(cost, float)/2, len(d)).copy()
    t = sim(d.open.values, d.high.values, d.low.values, d.close.values, f.atr.values.astype(float), np.asarray(sig, dtype=np.int64), sl, rr, maxbars, trail, hc, part)
    t = pd.DataFrame(t, columns=["e", "x", "dir", "gross", "cost"])
    if len(t) == 0: return t
    e, x = t.e.astype(int), t.x.astype(int)
    t["t"] = d.index[e]; t["tx"] = d.index[x]
    nights = (f.day.values[x] - f.day.values[e]).astype("timedelta64[D]").astype(float)
    t["swap"] = nights*swap*d.open.values[e]/(sl*f.atr.values[e-1])
    t["R"] = t.gross - t.cost - t.swap
    return t

def stats(t):
    if len(t) < 5: return dict(n=len(t))
    r = t.R; eq = r.cumsum(); w = r[r > 0].sum(); ls = -r[r < 0].sum()
    se = r.std()/np.sqrt(len(r))
    return dict(n=len(t), win=round(100*(r > 0).mean(), 1), avgR=round(r.mean(), 3), PF=round(w/ls, 2) if ls > 0 else np.nan,
                sumR=round(r.sum(), 1), maxDD=round((eq.cummax()-eq).max(), 1), t=round(r.mean()/se, 2))
