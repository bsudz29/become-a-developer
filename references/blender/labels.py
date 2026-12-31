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
