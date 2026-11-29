import numpy as np, scipy.io.wavfile as w
from scipy.signal import butter, lfilter
SR=44100
rng=np.random.default_rng(11)
def t(d): return np.arange(int(SR*d))/SR
def lp(x,f): b,a=butter(2,f/(SR/2)); return lfilter(b,a,x)
def norm(x,g=0.9): x=x-np.mean(x); return x/np.max(np.abs(x))*g
# ship horn: two blasts, a low reedy tone with a slow swell and a little air
def blast(d, f0=138.0):
    tt=t(d)
    f=f0*(1-0.03*np.exp(-tt/0.12))
    ph=2*np.pi*np.cumsum(f)/SR
    x=sum(np.sin(k*ph+0.3*k)/k**1.1 for k in range(1,14))
    x+=0.6*sum(np.sin(k*ph*1.498)/k**1.3 for k in range(1,9))   # a fifth above: two-tone horn
    x=np.tanh(1.4*x)
    air=lp(rng.standard_normal(len(tt)),1800)*0.25
    e=np.minimum(tt/0.18,1)*np.minimum((d-tt)/0.5,1)
    return (x+air)*e
gap=np.zeros(int(SR*0.55))
horn=np.concatenate([blast(1.3),gap,blast(3.2),np.zeros(int(SR*1.5))])
# far-off: soften and add a long tail
horn=lp(horn,1400)
tail=np.zeros(len(horn)); dly=int(SR*0.31)
echo=horn.copy()
for i in range(1,6):
    tail[dly*i:]+=echo[:-dly*i]*0.45**i
horn=norm(horn+lp(tail,900)*0.8,0.85)
w.write('ShipHorn.wav',SR,(horn*32767).astype(np.int16))
# ending theme: slow pad on D with a simple bell line, 34 s
D=34.0; tt=t(D)
def pad(freqs, start, dur, amp=1.0):
    out=np.zeros(len(tt)); i0=int(start*SR); n=min(int(dur*SR),len(tt)-i0); x=np.arange(n)/SR
    e=np.minimum(x/3.0,1)*np.minimum((dur-x)/3.5,1); e=np.clip(e,0,1)
    s=np.zeros(n)
    for f in freqs:
        for det in (-0.35,0,0.4):
            ff=f*(2**(det/120))
            s+=np.sin(2*np.pi*ff*x+rng.uniform(0,6.28))+0.35*np.sin(2*np.pi*2*ff*x)+0.12*np.sin(2*np.pi*3*ff*x)
    out[i0:i0+n]=s*e*amp/len(freqs); return out
N={'D2':73.42,'A2':110.0,'D3':146.83,'F#3':185.0,'A3':220.0,'B2':123.47,'B3':246.94,'G2':98.0,'G3':196.0,'D4':293.66,'E4':329.63,'F#4':369.99,'A4':440.0,'B4':493.88,'D5':587.33,'E3':164.81,'C#4':277.18,'E5':659.25,'F#5':739.99}
m=np.zeros(len(tt))
m+=pad([N['D2'],N['A2'],N['D3'],N['F#3'],N['A3']],0,10.5)
m+=pad([N['B2'],N['F#3'],N['B3'],N['D4']],8,9.5)
m+=pad([N['G2'],N['D3'],N['G3'],N['B3'],N['D4']],15.5,9.5)
m+=pad([N['D2'],N['A2'],N['D3'],N['F#3'],N['A3'],N['D4']],23,11)
def bell(f,start,amp=0.5):
    out=np.zeros(len(tt)); i0=int(start*SR); n=min(int(5*SR),len(tt)-i0); x=np.arange(n)/SR
    s=(np.sin(2*np.pi*f*x)+0.4*np.sin(2*np.pi*2.01*f*x)*np.exp(-x/0.6)+0.2*np.sin(2*np.pi*3.02*f*x)*np.exp(-x/0.3))*np.exp(-x/1.6)*np.minimum(x/0.01,1)
    out[i0:i0+n]=s*amp; return out
for f,s in [('F#4',3),('A4',4.5),('D5',6),('B4',9.5),('A4',11),('F#4',12.5),('D4',14),('B4',17),('D5',18.5),('E5',20),('D5',21.5),('F#5',25),('E5',26.5),('D5',28),('A4',30)]:
    m+=bell(N[f],s,0.55)
m=lp(m,3200)
# simple reverb: a few feedback delays
rev=np.zeros(len(m))
for d,g in [(0.211,0.5),(0.337,0.42),(0.479,0.36),(0.613,0.3)]:
    k=int(d*SR); y=m.copy()
    for i in range(1,7):
        if k*i<len(m): rev[k*i:]+=y[:-k*i]*g**i
m=norm(m+0.6*lp(rev,2200),0.8)
fade=np.minimum((D-tt)/4,1); m*=np.clip(fade,0,1)
w.write('EndingTheme.wav',SR,(m*32767).astype(np.int16))
print(len(horn)/SR,len(m)/SR)
