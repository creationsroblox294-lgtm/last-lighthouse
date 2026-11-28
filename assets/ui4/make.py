from PIL import Image, ImageDraw
import math
S=4; N=256; W=N*S
def canvas(): 
    im=Image.new('RGBA',(W,W),(0,0,0,0)); return im, ImageDraw.Draw(im)
def P(*pts): return [(x*S,y*S) for x,y in pts]
def save(im,name): im.resize((N,N),Image.LANCZOS).save(name+'.png')
def shade(c,f): return tuple(int(max(0,min(255,v*f))) for v in c)+(255,)
def rot(pts,cx,cy,a):
    a=math.radians(a); return [(cx+(x-cx)*math.cos(a)-(y-cy)*math.sin(a), cy+(x-cx)*math.sin(a)+(y-cy)*math.cos(a)) for x,y in pts]
def rrect(d,box,r,fill): d.rounded_rectangle([box[0]*S,box[1]*S,box[2]*S,box[3]*S],r*S,fill=fill)
def ell(d,box,fill): d.ellipse([box[0]*S,box[1]*S,box[2]*S,box[3]*S],fill=fill)
# Wood: two stacked logs seen at an angle
def wood():
    im,d=canvas(); base=(168,124,82)
    for (cx,cy,a,f) in ((128,158,-18,0.82),(128,104,-18,1.0)):
        body=rot([(46,cy-26),(200,cy-26),(200,cy+26),(46,cy+26)],cx,cy,a)
        d.polygon(P(*body),fill=shade(base,f*0.8))
        ex,ey=rot([(200,cy)],cx,cy,a)[0]; d.ellipse([(ex-16)*S,(ey-27)*S,(ex+16)*S,(ey+27)*S],fill=shade((222,186,138),f))
        d.ellipse([(ex-8)*S,(ey-14)*S,(ex+8)*S,(ey+14)*S],fill=shade((196,156,108),f))
        sx,sy=rot([(46,cy)],cx,cy,a)[0]; d.ellipse([(sx-16)*S,(sy-27)*S,(sx+16)*S,(sy+27)*S],fill=shade(base,f*0.8))
    save(im,'Wood')
def gear():
    im,d=canvas(); c=(150,158,168); cx=cy=128
    for i in range(8):
        a=i*45; t=rot([(cx-17,cy-98),(cx+17,cy-98),(cx+22,cy-60),(cx-22,cy-60)],cx,cy,a); d.polygon(P(*t),fill=shade(c,1))
    ell(d,(cx-74,cy-74,cx+74,cy+74),shade(c,1)); ell(d,(cx-52,cy-52,cx+52,cy+52),shade(c,0.78)); ell(d,(cx-26,cy-26,cx+26,cy+26),(0,0,0,0))
    # punch the hole
    hole=Image.new('L',(W,W),255); ImageDraw.Draw(hole).ellipse([(cx-26)*S,(cy-26)*S,(cx+26)*S,(cy+26)*S],fill=0)
    im.putalpha(Image.composite(im.split()[3],Image.new('L',(W,W),0),hole)); save(im,'Scrap')
def drop(name,c,hi):
    im,d=canvas(); cx=128
    pts=[]
    for i in range(0,361,4):
        a=math.radians(i); r=70
        x=cx+r*math.sin(a); y=152-r*math.cos(a)
        if y<152: 
            k=(152-y)/70; x=cx+(x-cx)*(1-k*0.92)**0.9; y=152-(152-y)*1.75
        pts.append((x,y))
    d.polygon(P(*pts),fill=shade(c,1))
    ell(d,(88,150,116,190),shade(hi,1))
    save(im,name)
def fish(name,c,belly,raw):
    im,d=canvas()
    body=[(40,128)]+[(40+ (i/30)*150, 128-52*math.sin(math.pi*(i/30))**0.8) for i in range(31)]+[(190+ (0),128)]+[(190-(i/30)*150,128+52*math.sin(math.pi*(i/30))**0.8) for i in range(31)]
    d.polygon(P(*body),fill=shade(c,1))
    lower=[(40,128)]+[(40+(i/30)*150,128+52*math.sin(math.pi*(i/30))**0.8) for i in range(31)]
    d.polygon(P(*lower),fill=shade(belly,1))
    d.polygon(P((180,128),(232,84),(222,128),(232,172)),fill=shade(c,0.85))
    d.polygon(P((104,82),(134,54),(150,84)),fill=shade(c,0.85))
    ell(d,(66,108,82,124),(20,22,26,255) if raw else (60,34,20,255))
    if not raw:
        for x in (110,134,158): d.line(P((x,104),(x-10,150)),fill=(96,52,26,255),width=5*S)
    save(im,name)
def ore():
    im,d=canvas(); rock=(104,106,112)
    d.polygon(P((38,170),(70,92),(132,58),(196,84),(222,150),(190,206),(84,210)),fill=shade(rock,1))
    d.polygon(P((70,92),(132,58),(120,128),(84,140)),fill=shade(rock,1.22))
    d.polygon(P((132,58),(196,84),(170,134),(120,128)),fill=shade(rock,1.08))
    d.polygon(P((38,170),(84,140),(84,210)),fill=shade(rock,0.85))
    for pts in (((98,150),(124,138),(138,160),(112,176)),((150,146),(182,150),(176,180),(152,172)),((132,92),(152,84),(160,104),(140,110))):
        d.polygon(P(*pts),fill=(214,132,78,255))
    save(im,'Ore')
def crystal():
    im,d=canvas(); c=(92,214,206)
    def shard(cx,by,h,w,a,f):
        pts=rot([(cx-w,by),(cx-w,by-h*0.72),(cx,by-h),(cx+w,by-h*0.72),(cx+w,by)],cx,by,a); d.polygon(P(*pts),fill=shade(c,f))
        l=rot([(cx-w,by),(cx-w,by-h*0.72),(cx,by-h),(cx,by)],cx,by,a); d.polygon(P(*l),fill=shade(c,f*1.25))
    shard(84,206,96,20,-24,0.75); shard(176,206,108,22,22,0.8); shard(128,212,168,28,0,1.0); shard(104,212,70,14,-8,0.9); shard(158,212,62,13,10,0.9)
    save(im,'Crystal')
def flask():
    im,d=canvas(); g=(236,198,104)
    rrect(d,(108,36,148,60),6,(120,96,60,255)); rrect(d,(114,58,142,96),4,shade((200,206,214),1))
    d.polygon(P((114,94),(142,94),(196,196),(186,216),(70,216),(60,196)),fill=shade((200,206,214),1))
    d.polygon(P((98,140),(158,140),(190,196),(182,208),(74,208),(66,196)),fill=shade(g,1))
    save(im,'WhaleOil')
def coin():
    im,d=canvas(); b=(206,168,98)
    ell(d,(34,34,222,222),shade(b,0.72)); ell(d,(46,46,210,210),shade(b,1)); ell(d,(66,66,190,190),shade(b,0.84))
    d.polygon(P((128,82),(140,116),(176,118),(148,140),(158,176),(128,154),(98,176),(108,140),(80,118),(116,116)),fill=shade(b,1.15))
    save(im,'Brass')
def pack():
    im,d=canvas(); c=(140,112,84)
    rrect(d,(60,70,196,220),30,shade(c,1)); rrect(d,(84,40,172,96),26,shade(c,0.8)); rrect(d,(98,54,158,84),14,(0,0,0,0))
    hole=Image.new('L',(W,W),255); ImageDraw.Draw(hole).rounded_rectangle([98*S,54*S,158*S,70*S],10*S,fill=0)
    rrect(d,(60,70,196,220),30,shade(c,1)); rrect(d,(60,100,196,132),0,shade(c,0.8)); rrect(d,(84,150,172,204),12,shade(c,1.2)); rrect(d,(120,92,136,140),4,shade((206,168,98),1))
    save(im,'Backpack')
def flame():
    im,d=canvas()
    pts=[(128,30),(170,96),(190,150),(172,204),(128,226),(84,204),(66,150),(92,112),(104,140),(110,84)]
    d.polygon(P(*pts),fill=(240,150,60,255)); d.polygon(P((128,110),(154,160),(146,204),(128,214),(110,204),(102,168)),fill=(255,220,120,255)); save(im,'LampFlame')
wood(); gear(); drop('Oil',(196,132,48),(240,196,120)); fish('RawFish',(120,146,166),(176,196,208),True); fish('CookedFish',(190,112,56),(222,156,92),False); ore(); crystal(); flask(); coin(); pack(); flame()
# contact sheet for a look
names=['Wood','Scrap','Oil','RawFish','CookedFish','Ore','Crystal','WhaleOil','Brass','Backpack','LampFlame']
sheet=Image.new('RGBA',(256*6,256*2),(18,20,26,255))
for i,n in enumerate(names):
    im=Image.open(n+'.png'); sheet.alpha_composite(im,((i%6)*256,(i//6)*256))
sheet.save('sheet.png')
