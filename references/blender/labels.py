# Label and perforation textures for the server parts. Run after pcb.py.
import os,math
os.makedirs('out',exist_ok=True)
from pcb import label,F,FN
from PIL import Image,ImageDraw,ImageFont
W=(255,255,255)
label('out/lab_nvme.png',(1024,256),(28,31,36),[('r',0,0,26,256,(70,170,150)),('t',52,30,'DEVBLOCK',62,W),('t',52,110,'NVMe SSD  500 GB',56,(210,216,222),1),('t',52,184,'M.2 2280   PCIe 3.0 x4   3.3V 2.1A',30,(150,156,164),1),('r',700,34,990,150,(240,240,236)),('bar',716,50,974,134,4),('t',704,172,'SN 0482-1177-DB',30,(150,156,164),1)])
label('out/lab_psu.png',(1024,512),(234,233,226),[('r',0,0,1024,96,(38,42,48)),('t',30,14,'DEVBLOCK  200W',64,W),('t',30,116,'SERVER POWER SUPPLY   MODEL DB-200S',34),('r',30,170,994,174,(60,64,70)),('t',30,186,'AC INPUT   100-240V~  4A  50/60Hz',34,None,1),('r',30,240,994,243,(60,64,70)),('t',30,254,'DC OUTPUT    +12V        +5V        +3.3V       5VSB',34,None,1),('t',30,302,'MAX LOAD       14A          8A           8A            2A',34,None,1),('r',30,356,994,359,(60,64,70)),('bar',30,380,480,470,9),('t',520,376,'CAUTION: DO NOT OPEN',36,(176,48,40)),('t',520,424,'No user parts inside',32,None,1)])
label('out/lab_cpu.png',(512,512),(186,190,194),[('t',92,120,'DEVCORE',74,(84,88,94)),('t',92,206,'S2-1200',60,(84,88,94),1),('t',92,276,'2.40 GHz   4 CORE',36,(96,100,106),1),('t',92,322,'L418 B207  0193',36,(96,100,106),1)])
label('out/lab_cool.png',(512,512),(58,62,68),[('t',84,170,'DEV',150,(216,220,224)),('r',86,340,426,350,(70,170,150))])
label('out/lab_case.png',(1024,192),(24,26,30),[('t',30,40,'DEVBLOCK',100,(226,230,234)),('t',610,62,'S-200 SERVER',56,(120,200,184),1)])
label('out/lab_fan.png',(256,256),(30,33,37),[('t',46,70,'DEV',74,(200,206,212)),('t',52,146,'12V 0.2A',36,(140,146,152),1)])
label('out/lab_tape.png',(1024,256),(214,196,140),[('t',60,40,'DO NOT TURN OFF!!',92,(40,38,44)),('t',60,150,'(seriously)',64,(40,38,44),1)])
label('out/lab_old.png',(1024,192),(168,160,138),[('t',30,40,'DEVBLOCK',96,(86,80,66)),('t',620,64,'model 100',56,(120,96,70),1)]) if 0 else None
label('out/lab_st.png',(1024,192),(120,114,98),[('t',30,40,'DEVBLOCK',100,(226,218,196)),('t',630,62,'S-100',56,(216,170,96),1)])
def perf(name,w,h,p,r,bg,hole=(7,8,9),hexa=True):
    im=Image.new('RGB',(w,h),bg); d=ImageDraw.Draw(im); y=p*.7; k=0
    while y<h-p*.4:
        x=p*.7+(p/2 if k%2 else 0)
        while x<w-p*.4:
            pts=[(x+r*math.cos(math.pi/6+a*math.pi/3),y+r*math.sin(math.pi/6+a*math.pi/3)) for a in range(6)]
            d.polygon([(a+1.5,b+2) for a,b in pts],fill=tuple(min(255,c+34) for c in bg)); d.polygon(pts,fill=hole); x+=p
        y+=p*.866; k+=1
    im.save(name)
perf('out/perf_case.png',1024,1024,30,11.5,(48,52,58)); perf('out/perf_front.png',1024,1024,34,13.5,(44,47,52)); perf('out/perf_psu.png',512,512,34,14,(120,125,130))
perf('out/perf_psu2.png',512,512,40,16,(72,78,86)); perf('out/perf_old.png',1024,1024,36,13,(126,119,104))
label('out/lab_s100.png',(1024,192),(24,26,30),[('t',30,40,'DEVBLOCK',100,(226,230,234)),('t',630,62,'S-100',56,(120,200,184),1)])
def potato(n):
    im=Image.new('RGB',(256,256),(246,240,220)); d=ImageDraw.Draw(im); d.rounded_rectangle([4,4,251,251],24,outline=(60,140,90),width=10); d.ellipse([58,40,198,150],fill=(186,138,82),outline=(120,82,44),width=5)
    for x,y in ((92,72),(140,64),(166,98),(110,116)): d.ellipse([x,y,x+12,y+8],fill=(120,82,44))
    f=ImageFont.truetype(F,32); d.text((34,164),'100% POTATO',font=ImageFont.truetype(F,27),fill=(50,60,50)); d.text((62,200),'POWERED',font=ImageFont.truetype(F,27),fill=(50,60,50)); im.save(n)
potato('out/lab_potato.png')
label('out/lab_home.png',(1024,192),(196,187,160),[('r',0,150,1024,170,(80,130,150)),('t',30,24,'HOMEBASE 98',104,(70,66,56))])
label('out/lab_office.png',(1024,192),(30,33,37),[('r',0,150,1024,170,(70,170,150)),('t',30,24,'OFFICE PRO',104,(220,224,228))])
label('out/lab_cd.png',(512,64),(200,192,168),[('t',10,14,'52x MAX',34,(90,86,74)),('t',330,14,'COMPACT',34,(90,86,74),1)])
label('out/lab_hdd.png',(512,512),(232,230,220),[('r',0,0,512,90,(150,50,44)),('t',24,14,'SPINTECH',60,W),('t',24,116,'20.0 GB HARD DISK',42),('t',24,176,'5400 RPM   ATA/66',32,None,1),('bar',24,240,480,320,5),('t',24,350,'+5V 0.6A  +12V 0.5A',30,None,1),('t',24,400,'WARRANTY VOID IF OPENED',28,(170,50,44),1)])
label('out/lab_psu2.png',(1024,512),(226,222,206),[('r',0,0,1024,96,(150,50,44)),('t',30,14,'HOMEBASE  145W',64,W),('t',30,116,'SWITCHING POWER SUPPLY  MODEL HB-145',34),('r',30,170,994,174,(60,64,70)),('t',30,186,'AC INPUT   115/230V~  3A  50/60Hz',34,None,1),('t',30,254,'DC OUTPUT    +5V  14A     +12V  5A     +3.3V  8A',34,None,1),('bar',30,330,480,440,2),('t',520,340,'WARNING: HAZARDOUS',34,(176,48,40)),('t',520,390,'AREA INSIDE',34,(176,48,40))])
def gpu(n,bg,ac,t,s): label(n,(1024,128),bg,[('r',0,0,20,128,ac),('t',44,10,t,88,(230,234,238)),('t',700,40,s,52,ac)])
gpu('out/lab_gb.png',(52,56,62),(110,168,216),'PIXEL 200','BASIC'); gpu('out/lab_gp.png',(30,32,36),(232,150,60),'PIXEL 600','PRO'); gpu('out/lab_ge.png',(22,23,28),(170,110,240),'PIXEL 900 X','ELITE')
for n,bg,ac in (('lab_rp',(40,43,48),(232,150,60)),('lab_re',(24,25,30),(170,110,240))): label(f'out/{n}.png',(256,256),bg,[('t',30,64,'DEV',86,(226,230,234)),('r',34,170,222,186,ac)])
label('out/lab_ram16.png',(1024,384),(236,236,230),[('r',0,0,1024,70,(70,150,205)),('t',24,8,'DEVBLOCK',50,W),('t',24,92,'8 GB',92),('t',28,205,'PC4-2666  UNBUFFERED  1.2V',38,(70,74,80)),('bar',28,262,520,350,4),('t',560,280,'DESKTOP MEMORY',32,(90,94,100))])
CB=(192,147,95); INK=(74,50,30)
def boxprint(n,t,s,ac,sz=(1024,512)):
    k=sz[1]/512; label(n,sz,CB,[('t',50,int(40*k),'DEVBLOCK',int(90*k),INK),('r',50,int(150*k),50+int(430*k),int(162*k),ac),('t',50,int(180*k),t,int(74*k),INK),('t',50,int(275*k),s,int(40*k),INK,1),('t',50,int(400*k),'THIS SIDE UP    FRAGILE    KEEP DRY',int(36*k),INK,1)])
    im=Image.open(n); d=ImageDraw.Draw(im); x=sz[0]-int(230*k); y=int(70*k); q=int(1*k) or 1
    for dx in (0,int(95*k)): d.polygon([(x+dx+int(35*k),y),(x+dx+int(75*k),y+int(55*k)),(x+dx-int(5*k),y+int(55*k))],fill=INK); d.rectangle([x+dx+int(24*k),y+int(55*k),x+dx+int(46*k),y+int(130*k)],fill=INK)
    d.rectangle([x-int(5*k),y+int(145*k),x+int(170*k),y+int(156*k)],fill=INK); im.save(n)
boxprint('out/lab_bsrv.png','SERVER','RACK MOUNT  1 PC',(70,165,149)); boxprint('out/lab_bnet.png','NETWORK SWITCH','3 PORTS  1 PC',(60,120,200)); boxprint('out/lab_bpow.png','POWER STRIP','3 OUTLETS  1 PC',(210,140,60)); boxprint('out/lab_bprt.png','COMPUTER PARTS','HANDLE WITH CARE',(70,165,149))
label('out/lab_ship.png',(768,512),(240,238,232),[('r',0,0,768,76,(40,42,46)),('t',24,14,'HARDWARE STORE',46,W),('t',24,100,'SHIP TO:',30,None,1),('t',24,140,'YOUR STUDIO',64),('t',24,220,'NEXT TO THE POTATO',34,None,1),('bar',24,300,740,430,4),('t',24,446,'HS-0098 2261',34,None,1)])
label('out/lab_net.png',(1024,160),(22,24,28),[('r',0,0,16,160,(70,150,230)),('t',44,14,'DEVBLOCK',62,(232,236,240)),('t',44,92,'NET-3 SWITCH',40,(110,180,240))])
label('out/lab_strip.png',(768,160),(232,226,208),[('t',20,12,'DEVBLOCK',56,(70,66,56)),('t',20,86,'15A  125V  1875W  3 OUTLETS',34,(110,104,90),1)])
