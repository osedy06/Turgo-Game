import numpy as np, sys
SR=44100; BPM=128; beat=60/BPM; bar=4*beat
bars=32; N=int(SR*bars*bar)
L=np.zeros(N); R=np.zeros(N)
rng=np.random.default_rng(7)
def idx(t): return int(t*SR)
def add(sig,t,pan=0.0,g=1.0):
    i=idx(t); j=min(N,i+len(sig)); s=sig[:j-i]*g
    L[i:j]+=s*(1-pan)*0.5*2**0.5*0.7; R[i:j]+=s*(1+pan)*0.5*2**0.5*0.7
def mtof(m): return 440*2**((m-69)/12)
def env(n,a=0.005,d=0.1,s=0.6,r=0.1,length=None):
    e=np.ones(n)*s; na=int(a*SR); nd=int(d*SR); nr=int(r*SR)
    e[:na]=np.linspace(0,1,na) if na>0 else e[:na]
    e[na:na+nd]=np.linspace(1,s,len(e[na:na+nd]))
    if nr>0: e[-nr:]*=np.linspace(1,0,nr)
    return e
def saw(f,n,det=0.0):
    t=np.arange(n)/SR; return 2*((t*f*(1+det))%1)-1
def lp(x,a):  # one-pole
    y=np.empty_like(x); acc=0.0
    for k in range(len(x)): acc+= a*(x[k]-acc); y[k]=acc
    return y
def lpf(x,cut):
    a=1-np.exp(-2*np.pi*cut/SR)
    from scipy.signal import lfilter
    return lfilter([a],[1,-(1-a)],x)
try:
    import scipy
except ImportError:
    pass
# drums
def kick():
    n=int(0.35*SR); t=np.arange(n)/SR
    f=45+110*np.exp(-t*28); ph=2*np.pi*np.cumsum(f)/SR
    return np.sin(ph)*np.exp(-t*7)*1.1+ (rng.uniform(-1,1,n)*np.exp(-t*120))*0.2
def clap():
    n=int(0.25*SR); t=np.arange(n)/SR; nz=rng.uniform(-1,1,n)
    e=np.exp(-t*22)+0.6*np.exp(-np.maximum(t-0.012,0)*30)*(t>0.012)
    return lpf(nz,3500)*e*0.55
def hat(open_=False):
    n=int((0.18 if open_ else 0.05)*SR); t=np.arange(n)/SR; nz=rng.uniform(-1,1,n)
    hp=nz-lpf(nz,7000)
    return hp*np.exp(-t*(18 if open_ else 70))*0.2
K=kick(); C=clap(); H=hat(); HO=hat(True)
# progression Am F C G (2 bars? no: 1 bar each, repeat)
prog=[(57,[57,60,64]),(53,[53,57,60]),(48,[48,52,55,59]),(55,[55,59,62])]
pump=np.ones(N)
for b in range(bars*4):
    t0=b*beat; i=idx(t0); n=int(beat*SR)
    seg=np.linspace(0,1,n); pump[i:i+n]=np.minimum(1,0.25+seg*2.2)[:len(pump[i:i+n])]
sec=lambda b: 'intro' if b<4 else ('A' if b<12 else ('B' if b<20 else ('A2' if b<28 else 'out')))
pad=np.zeros(N); bass=np.zeros(N); lead=np.zeros(N)
for b in range(bars):
    s=sec(b); root,ch=prog[b%4]; t0=b*bar
    # drums
    for q in range(4):
        tq=t0+q*beat
        if s!='intro' or q%2==0: add(K,tq,0,0.95 if s!='intro' else 0.6)
        if s in('A','B','A2') or (s=='out'): add(HO,tq+beat/2,0.3,0.8)
        if s!='intro':
            for h in range(4): add(H,tq+h*beat/4,-0.3,0.5+0.3*(h%2))
        if q in(1,3) and s!='intro': add(C,tq,0.05,0.9)
    # pad (supersaw) whole bar
    n=int(bar*SR); i=idx(t0)
    p=np.zeros(n)
    for m in ch:
        for d in(-0.006,0,0.007): p+=saw(mtof(m+12),n,d)
    p=lpf(p,1800 if s in('B',) else 1200)*env(n,0.05,0.2,0.8,0.1)*0.07
    pad[i:i+n]+=p
    # bass: rolling 16ths offbeat pattern
    if s!='intro' or b>=2:
        for k in range(16):
            if k%4==0: continue
            nn=int(beat/4*SR*0.9); f=mtof(root-12 + (12 if k%8==6 else 0))
            x=saw(f,nn)+0.5*np.sign(np.sin(2*np.pi*f*np.arange(nn)/SR))
            x=lpf(x,700+500*(k%3))*env(nn,0.003,0.05,0.5,0.02)*0.22
            j=idx(t0+k*beat/4); bass[j:j+nn]+=x[:max(0,min(nn,N-j))]
    # lead arp in B and A2
    if s in('B','A2'):
        pat=[0,1,2,1,2,0,1,2] if s=='B' else [2,1,0,1,2,1,0,2]
        notes=ch+[ch[0]+12]
        for k in range(16):
            m=notes[pat[k%8]%len(notes)]+12+(12 if (s=='B' and k%16>=12) else 0)
            nn=int(beat/4*SR*0.95); f=mtof(m)
            x=(np.sign(np.sin(2*np.pi*f*np.arange(nn)/SR))*0.6+saw(f,nn,0.004)*0.4)
            x=lpf(x,3200)*env(nn,0.002,0.06,0.35,0.03)*0.09
            j=idx(t0+k*beat/4); lead[j:j+nn]+=x[:max(0,min(nn,N-j))]
    # riser before B and before A2
    if b in(11,19,27):
        n=int(bar*SR); i=idx(t0); t=np.arange(n)/SR
        nz=rng.uniform(-1,1,n); lo=lpf(nz,900); x=(lo*(1-t/bar)+(nz-lo)*(t/bar))*(t/bar)**2*0.22
        L[i:i+n]+=x*0.7; R[i:i+n]+=x*0.7
mixc=pad*pump*1.0+bass*pump
L+=mixc*0.85+lead*0.75; R+=mixc*0.85+lead*0.95
# simple stereo delay on lead
d=int(beat*0.75*SR); R[d:]+=lead[:-d]*0.3; L[d:]+=lead[:-d]*0.2
st=np.stack([L,R],1)
st=np.tanh(st*1.2)/np.tanh(1.2)
st/=np.max(np.abs(st))*1.12
# short crossfade at loop end for seamless loop
import wave
pcm=(st*32767).astype(np.int16)
with wave.open(sys.argv[1],'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
print("ok", N/SR, "s")
