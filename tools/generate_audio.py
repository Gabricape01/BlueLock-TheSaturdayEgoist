"""Original procedural sound design for The Saturday Egoist. No external samples.
Run with Python 3 + NumPy. Mono 24 kHz PCM, fixed seed for reproducibility.
"""
from pathlib import Path
import wave
import numpy as np
RATE=24000
OUT=Path(__file__).resolve().parents[1]/"assets"/"audio"
OUT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(5913)
def time(d): return np.arange(round(d*RATE))/RATE
def noise(t):
    x=rng.uniform(-1,1,len(t))
    return np.convolve(x,[.20,.35,.30,.15],mode="same")
def tone(t,f): return np.sin(2*np.pi*f*t)
def sweep(t,a,b): return np.sin(2*np.pi*(a*t+(b-a)*t*t/(2*max(t[-1],1/RATE))))
def write(name,x,loop=False):
    x=np.asarray(x,dtype=float)
    if not loop:
        n=min(len(x)//2,round(.008*RATE))
        x[:n]*=np.linspace(0,1,n); x[-n:]*=np.linspace(1,0,n)
    # A quiet, short indoor reflection. No hard clipping.
    if not loop:
        dry=x.copy()
        for delay,gain in [(0.037,.12),(.071,.07),(.113,.035)]:
            k=round(delay*RATE)
            if k<len(x): x[k:]+=dry[:-k]*gain
    x=x/max(1,np.max(np.abs(x))/.88)
    with wave.open(str(OUT/(name+".wav")),"wb") as w:
        w.setparams((1,2,RATE,0,"NONE","not compressed"))
        w.writeframes((x*32767).astype("<i2").tobytes())
def impact(name,d,f,decay,gain):
    t=time(d)
    x=gain*(.65*sweep(t,f,f*.48)*np.exp(-t*decay)+.45*noise(t)*np.exp(-t*decay*1.6))
    write(name,x)
for a in [("pass",.28,145,30,.73),("shot",.42,100,14,1.0),("receive",.22,175,38,.50),("catch",.31,110,24,.60),("parry",.35,190,20,.82),("intercept",.28,125,24,.72),("challenge",.35,90,20,.80),("deflect",.28,220,27,.56),("step",.17,85,40,.27)]: impact(*a)
t=time(.65); write("curve",.27*noise(t)*np.sin(np.pi*t/.65)**2+.13*sweep(t,290,820)*np.sin(np.pi*t/.65)**2)
t=time(.7); write("net",.30*noise(t)*np.exp(-t*7)*(0.5+0.5*np.sin(2*np.pi*24*t)**2))
t=time(.16); write("click",.28*tone(t,880)*np.exp(-t*30)+.11*tone(t,1320)*np.exp(-t*40))
t=time(.42); write("rewind",.25*sweep(t,1000,220)*np.sin(np.pi*t/.42)**2)
t=time(.55); write("out",.27*sweep(t,390,145)*np.exp(-t*5))
for i,f in enumerate([180,240,310,160,125,270]):
    t=time(.85); env=np.sin(np.pi*t/.85)**1.5
    write("flow_"+str(i),env*(.25*sweep(t,f,f*2.7)+.13*sweep(t,f*1.5,f*4.05)+.12*noise(t)))
for name,notes in [("goal",[220,277.18,329.63,440]),("success",[261.63,329.63,392,523.25])]:
    t=time(1.35); x=np.zeros_like(t)
    for i,f in enumerate(notes):
        u=t-i*.12
        x+=np.where(u>=0,.16*(tone(u,f)+.25*tone(u,f*2))*np.exp(-np.maximum(u,0)*3),0)
    write(name,x)
# Two original 8-second synth loops, exact integer number of beats.
for name,intense in [("ambient",False),("tension",True)]:
    t=time(8); x=np.zeros_like(t)
    for beat in range(16):
        start=beat*.5
        u=t-start
        mask=u>=0
        f=[55,55,65.406,49][beat//4]
        x+=np.where(mask,(.18 if intense else .10)*tone(u,f)*np.exp(-np.maximum(u,0)*7),0)
        if intense and beat%2==0:
            x+=np.where(mask,.16*np.sin(2*np.pi*(82*u-22*u*u))*np.exp(-np.maximum(u,0)*18),0)
        if intense:
            v=u-.25
            x+=np.where(v>=0,.035*noise(t)*np.exp(-np.maximum(v,0)*24),0)
    for f in [110,164.75,220]:
        x+=.018*tone(t,f)*(0.5+0.5*tone(t,.25))
    fade=round(.025*RATE)
    x[:fade]*=np.linspace(0,1,fade); x[-fade:]*=np.linspace(1,0,fade)
    write(name,x,True)
print("Generated",len(list(OUT.glob("*.wav"))),"original WAV files")
