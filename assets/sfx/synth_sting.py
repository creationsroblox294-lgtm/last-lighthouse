import numpy as np, scipy.io.wavfile as w
from scipy.signal import butter, lfilter
SR=44100; rng=np.random.default_rng(4)
def lp(x,f): b,a=butter(2,f/(SR/2)); return lfilter(b,a,x)
def hp(x,f): b,a=butter(2,f/(SR/2),'high'); return lfilter(b,a,x)
D=5.0; t=np.arange(int(SR*D))/SR
# a low swell that rises into a hit, then a long cold tail; breathy whisper noise on top
swell=np.clip(t/2.2,0,1)**3
drone=sum(np.sin(2*np.pi*f*t*(1+0.004*np.sin(2*np.pi*0.7*t+i)))/(i+1) for i,f in enumerate([41.2,61.7,82.4,87.3,123.5]))
drone*=swell*np.where(t<2.2,1,np.exp(-(t-2.2)/1.4))
hit_t=t-2.2; hit=np.where(hit_t>0,np.sin(2*np.pi*55*hit_t*np.exp(-hit_t*1.2))*np.exp(-hit_t/0.5),0)*1.6
air=hp(lp(rng.standard_normal(len(t)),5200),900)
breath=air*(0.25*swell*(0.6+0.4*np.sin(2*np.pi*5.3*t))**2)*np.where(t<2.2,1,np.exp(-(t-2.2)/0.9))
shriek=np.sin(2*np.pi*(880+420*np.clip(t/2.2,0,1)**2)*t)*0.05*swell**2*np.where(t<2.2,1,0)
x=drone*0.6+hit+breath+shriek
x=np.tanh(x*0.9); x=x/np.max(np.abs(x))*0.9
x*=np.clip((D-t)/0.6,0,1)
w.write('WatcherSting.wav',SR,(x*32767).astype(np.int16))
