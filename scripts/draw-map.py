"""Create the original Creek Echo tile map and icon. Requires Pillow."""
from pathlib import Path
import random
from PIL import Image, ImageDraw, ImageFilter

PROJECT = Path(__file__).resolve().parents[1]
ASSETS = PROJECT / "entry/src/main/resources/rawfile"
ASSETS.mkdir(parents=True, exist_ok=True)
rng = random.Random(410)
land = Image.new("RGB", (840, 480), "#769754")
d = ImageDraw.Draw(land)
solids = Image.new("L", land.size)
mask = ImageDraw.Draw(solids)
props = []


def begin_prop():
    global d
    layer = Image.new("RGBA", land.size)
    d = ImageDraw.Draw(layer)
    return layer


def end_prop(layer, feet):
    global d
    d = ImageDraw.Draw(land)
    bounds = layer.getbbox()
    if bounds:
        props.append((layer.crop(bounds), bounds[0], bounds[1], feet))


def rect(box, color):
    d.rectangle(box, fill=color)


def poly(points, color):
    d.polygon(points, fill=color)


def oval(box, color):
    d.ellipse(box, fill=color)


def line(points, color, width=1):
    d.line(points, fill=color, width=width)


def path(points, width=18):
    line(points, "#7e8c53", width + 6)
    line(points, "#ae9565", width + 2)
    line(points, "#d4b181", width)


def tree(x, y, palette=0, fruit=False):
    layer = begin_prop()
    palette = palette % 3
    dark, mid, lit = [
        ("#2a573f", "#3c754a", "#6b9c53"),
        ("#38724d", "#568d4a", "#86ae5e"),
        ("#385953", "#4b8065", "#76a47b"),
    ][palette]
    oval((x-14, y-4, x+16, y+5), "#5c7849")
    rect((x-3, y-14, x+4, y+3), "#664e3b")
    rect((x, y-12, x+2, y+1), "#a47a50")
    poly([(x-16,y-16),(x-17,y-25),(x-13,y-32),(x-8,y-34),(x-5,y-40),
          (x+4,y-41),(x+8,y-36),(x+13,y-34),(x+16,y-27),(x+15,y-17),
          (x+9,y-12),(x-8,y-11)],dark)
    poly([(x-14,y-23),(x-11,y-32),(x-6,y-33),(x-3,y-38),(x+4,y-37),
          (x+11,y-33),(x+14,y-27),(x+10,y-20),(x+5,y-19),(x+2,y-15),
          (x-6,y-18),(x-11,y-16)],mid)
    poly([(x-10,y-29),(x-5,y-34),(x+3,y-36),(x+8,y-31),(x+6,y-27),
          (x,y-29),(x-3,y-25),(x-10,y-24)], lit)
    rect((x-4,y-32,x-2,y-31), "#a6bd69")
    for dx,dy,w in [(-11,-23,4),(-2,-20,5),(6,-25,4),(-8,-30,3),(3,-32,3),(-5,-15,3)]:
        rect((x+dx,y+dy,x+dx+w,y+dy+1),lit if dy < -24 else mid)
    rect((x-2,y-9,x,y-6),"#b48751")
    if fruit:
        for dx,dy in [(-7,-20),(1,-25),(6,-23),(4,-16)]:
            rect((x+dx,y+dy,x+dx+2,y+dy+2),"#cb8c57")
            rect((x+dx,y+dy,x+dx,y+dy),"#f2c481")
    mask.rectangle((x-3,y-12,x+4,y+3),fill=255)
    end_prop(layer,y+3)


def rock(x,y,size=1):
    layer = begin_prop()
    sx=lambda i:x+i*size
    sy=lambda i:y+i*size
    poly([(sx(-7),sy(1)),(sx(-7),sy(-4)),(sx(-3),sy(-8)),(sx(4),sy(-7)),
          (sx(8),sy(-4)),(sx(9),sy(2)),(sx(3),sy(4)),(sx(-4),sy(4))],"#586760")
    poly([(sx(-6),sy(-3)),(sx(-3),sy(-7)),(sx(4),sy(-6)),(sx(7),sy(-3)),
          (sx(1),sy(-1))],"#aab09a")
    line([(sx(-3),sy(0)),(sx(1),sy(1)),(sx(6),sy(0))],"#778578")
    mask.rectangle((sx(-7),sy(-5),sx(7),sy(3)),fill=255)
    end_prop(layer,sy(4))


def bush(x,y,flower=False):
    poly([(x-8,y),(x-9,y-5),(x-6,y-8),(x-2,y-8),(x,y-11),(x+5,y-10),
          (x+8,y-7),(x+9,y),(x+3,y+2)],"#456c46")
    poly([(x-7,y-5),(x-3,y-7),(x,y-10),(x+5,y-8),(x+7,y-5),(x+3,y-3),
          (x-2,y-4)],"#78a35e")
    if flower:
        for dx,dy in ((-5,-4),(1,-7),(5,-5)):
            rect((x+dx,y+dy,x+dx+1,y+dy+1),"#e4a575")


def cabin(x,y,w,h,roof):
    layer = begin_prop()
    roofdark, roofmid, rooflight=roof
    rect((x-2,y+23,x+w+8,y+h+7), "#65804c")
    rect((x,y+26,x+w,y+h), "#67503e")
    rect((x+3,y+28,x+w-3,y+h-3), "#e6be82")
    for yy in range(y+31,y+h-4,6):
        line([(x+4,yy),(x+w-4,yy)],"#c49867")
    poly([(x-8,y+26),(x+w//2,y-2),(x+w+8,y+25),(x+w+5,y+31),(x-6,y+32)], roofdark)
    poly([(x-3,y+23),(x+w//2,y+1),(x+w+3,y+24)], roofmid)
    line([(x+4,y+19),(x+w//2,y+2),(x+w-3,y+19)],rooflight,2)
    for yy in range(y+9,y+27,5):
        diff=max(4,(yy-y)*w//52)
        line([(x+w//2-diff,yy),(x+w//2+diff,yy)],roofdark,1)
        for xx in range(x+w//2-diff+3,x+w//2+diff-3,9):
            rect((xx,yy+1,xx+2,yy+3),rooflight if (xx+yy)%3 == 0 else roofdark)
    rect((x+w//2-7,y+h-24,x+w//2+8,y+h-3), "#59453b")
    rect((x+w//2-4,y+h-21,x+w//2+5,y+h-3), "#997653")
    rect((x+w//2+3,y+h-12,x+w//2+4,y+h-10), "#e7c286")
    for xx in (x+10,x+w-24):
        rect((xx,y+h-26,xx+13,y+h-15),"#6d5b49")
        rect((xx+2,y+h-24,xx+11,y+h-17),"#819e94")
        line([(xx+7,y+h-23),(xx+7,y+h-18)],"#ecc396")
    rect((x+w-19,y+3,x+w-10,y+21), "#775749")
    rect((x+w-21,y+1,x+w-8,y+6), "#a7846c")
    mask.rectangle((x,y+18,x+w,y+h),fill=255)
    end_prop(layer,y+h)


poly([(0,143),(113,130),(249,192),(283,337),(0,340)],"#64894d")
poly([(330,206),(450,180),(599,195),(599,339),(335,339)],"#7ca05a")
poly([(340,0),(598,0),(598,142),(497,106),(420,116),(359,84)],"#829458")
poly([(0,0),(123,0),(183,26),(247,35),(255,92),(195,77),(148,40),(0,66)],"#608b53")
for _ in range(4500):
    x,y=rng.randrange(600),rng.randrange(340)
    tone=rng.choice(["#6b9250","#7fa15b","#84a65d","#759951","#678b49","#84a263","#789d56"])
    rect((x,y,x+rng.choice((0,1,2,4)),y),tone)
for _ in range(165):
    x,y=rng.randrange(600),rng.randrange(340)
    if rng.random() < 0.52:
        line([(x,y),(x+1,y-3),(x+2,y),(x+4,y-2)],"#598448")
    else:
        rect((x,y,x+1,y+1),rng.choice(["#e6ce86","#e6b681","#e0d694"]))

path([(38,168),(154,168),(213,150),(270,150),(368,149),(443,149),(560,154)],20)
path([(169,133),(169,198),(128,235),(107,247),(86,292),(40,319)],14)
path([(218,147),(240,126),(249,104)],12)
path([(359,150),(389,174),(406,223),(404,263),(360,270),(272,270),(216,251),(169,238)],15)
path([(441,151),(470,118),(495,101),(563,86)],15)
path([(421,151),(430,99),(431,88)],12)
path([(532,150),(550,174),(567,217),(558,286)],11)

# River banks and moving-water bed. Paths crossing it are drawn as boardwalks.
poly([(268,0),(337,0),(344,43),(335,81),(345,111),(336,156),(343,188),
      (338,228),(344,269),(339,311),(345,340),(267,340),(269,306),(271,267),
      (265,226),(272,194),(268,157),(268,110),(274,83),(274,48)],"#507b64")
rect((277,0,334,339),"#387781")
mask.rectangle((277,0,334,339),fill=255)
for x in range(278,335):
    color=rng.choice(["#438c93","#40858c","#4b9298","#448994","#3c808c","#538f96"]) if x not in (278,334) else "#79a58f"
    line([(x,0),(x,339)],color)
for _ in range(140):
    x,y=rng.randrange(279,327),rng.randrange(340)
    line([(x,y),(x+rng.randint(1,min(8,334-x)),y)],rng.choice(["#4b9a9b","#69aaa3","#3d7d89"]),1)
for row in (149,268):
    top=row-8
    mask.rectangle((267,top+1,344,top+16),fill=0)
    rect((267,top-2,344,top+20),"#635b4b")
    rect((268,top,343,top+17),"#a99065")
    for x in range(270,344,7):
        rect((x,top+1,min(x+4,343),top+16),rng.choice(["#cfad76","#bf9a69","#e0b783"]))
    line([(266,top),(344,top)],"#e1bc84",2)
    line([(266,top+17),(344,top+17)],"#806046",2)
    for xx in (270,291,318,341):
        rect((xx,top-4,xx+2,top+2),"#705846")
        rect((xx,top+14,xx+2,top+20),"#705846")

# North bluff and recessed old-mine mouth.
mine_face=[(475,0),(599,0),(599,66),(583,72),(552,67),(529,60),(505,64),(482,52)]
poly(mine_face,"#657267")
mask.polygon(mine_face,fill=255)
poly([(480,0),(599,0),(599,42),(579,38),(568,51),(538,52),(518,39),(502,46),(481,34)],"#8f987b")
poly([(492,17),(521,7),(558,12),(584,10),(596,21),(567,27),(533,22),(510,33)],"#a3a78b")
for xx,yy in [(488,49),(576,54),(593,79),(493,88),(570,99),(584,117),(575,202),(496,34)]:
    rock(xx,yy,1)
rect((528,27,561,60),"#505b55")
poly([(532,60),(533,40),(540,32),(553,32),(560,40),(559,60)],"#283f3e")
line([(531,60),(532,40),(539,33),(554,33),(560,40),(561,60)],"#ac906a",3)
for k in (0,1):
    line([(539+10*k,56),(530+24*k,75)],"#77776a",2)
for yy in range(59,78,5):
    line([(531,yy),(554,yy)],"#997c60",1)

# Workshop square and civic cottage.
cabin(102,64,110,67,("#754e42","#bd7956","#e7a572"))
cabin(382,42,90,47,("#435c64","#628991","#a4b7a2"))
rect((140,119,155,127),"#6f5840")
rect((142,118,153,123),"#ddaf70")
rect((188,110,200,129),"#7f6348")
line([(188,113),(201,113)],"#d3ae76",2)
oval((190,125,200,131),"#627a49")
for x,y in [(54,134),(90,183),(211,193),(365,117),(460,173),(481,130),(344,185)]:
    for dx,dy in [(-5,4),(2,7),(7,1)]:
        rect((x+dx,y+dy,x+dx+4,y+dy+2),"#e2c294")

# Fenced terraced garden. The renderer adds dynamic wet soil and plants.
mask.rectangle((420,216,559,302),fill=255)
rect((420,221,558,299),"#80684e")
rect((426,225,552,294),"#a17d52")
rect((431,230,547,289),"#966e52")
for y in (226,249,271,292):
    line([(424,y),(553,y)],"#c29762",1)
for x in range(422,559,13):
    rect((x,213,x+2,222),"#795d47")
    rect((x,296,x+2,307),"#795d47")
    rect((x,213,x+1,215),"#dcb179")
    rect((x,296,x+1,299),"#dcb179")
line([(420,217),(555,217)],"#c59864",2)
line([(420,300),(557,300)],"#c59864",2)
for y in range(219,302,11):
    rect((556,y,559,y+7),"#86694c")
line([(558,219),(558,299)],"#d4a56e",2)

for x,y in [(15,52),(43,60),(65,47),(82,49),(106,43),(132,36),(159,47),(186,51),
            (208,48),(240,48),(254,70),(27,103),(46,105),(62,118),(24,142),
            (19,224),(44,217),(22,243),(39,263),(19,285),(61,281),(24,320),(52,330),
            (116,330),(142,328),(197,334),(223,326),(249,333),
            (357,54),(370,46),(466,51),(356,99),(372,198),(358,219),(358,316),
            (382,326),(410,331),(442,338),(492,332),(580,345),(589,316),(584,266),
            (583,239),(586,186),(586,145),(584,100),(589,61)]:
    tree(x,y,rng.randrange(3))
for x,y,f in [(66,126,1),(89,151,1),(74,207,0),(212,116,0),(228,122,1),(229,209,1),
              (244,311,0),(366,138,1),(392,193,0),(474,192,1),(580,222,1),(575,287,0),
              (477,319,1),(399,205,1),(135,278,0),(167,308,1),(228,71,0)]:
    bush(x,y,f)
for x,y in [(34,171),(93,213),(244,185),(261,102),(350,50),(354,190),(575,113),
            (524,105),(551,190),(385,309),(214,307),(156,297)]:
    rock(x,y)
for x,y in [(237,93),(239,118),(347,234),(344,289),(507,188),(517,191),(431,311),(399,321),(72,315)]:
    for ox,oy in [(0,0),(2,-3),(5,2),(7,-2)]:
        rect((x+ox,y+oy,x+ox+1,y+oy+1),"#f0d592")

# The new land shares the old tile grid. No seam, border or scene loading between districts.
poly([(600,0),(840,0),(840,152),(792,145),(748,129),(699,147),(651,124),(598,133)],"#949963")
poly([(599,147),(669,129),(714,151),(778,147),(839,168),(839,344),(796,355),(721,332),(655,353),(598,320)],"#849c57")
poly([(0,340),(95,332),(219,337),(266,356),(275,479),(0,479)],"#729a63")
poly([(336,357),(469,328),(547,342),(606,324),(672,359),(793,328),(840,344),(840,479),(332,479)],"#76995d")
poly([(0,433),(87,442),(147,419),(227,439),(268,433),(271,479),(0,479)],"#659264")
for _ in range(4350):
    x,y = rng.randrange(840),rng.randrange(480)
    if x>=600 or y>=340:
        if 270<=x<=338 and y>=340:
            continue
        rect((x,y,x+rng.choice((0,1,2,4)),y),rng.choice(["#769554","#89a464","#7c9c60","#86a05f","#6f9251"]))

path([(552,152),(601,155),(641,142),(692,134),(734,117),(772,111),(809,116)],17)
path([(607,154),(628,185),(658,212),(669,259),(679,304),(653,344),(591,371),(556,329)],15)
path([(655,321),(698,345),(711,382),(702,430),(663,449),(571,450),(471,412),(398,406),(341,409)],14)
path([(37,315),(112,342),(145,378),(172,407),(223,413),(269,410)],15)
path([(171,405),(210,434),(242,450)],11)

poly([(272,339),(338,339),(345,380),(337,424),(350,479),(263,479),(270,434),(264,387)],"#547d68")
lower_river=[(277,339),(334,339),(337,371),(329,415),(345,479),(273,479),(278,429),(275,386)]
poly(lower_river,"#43868d")
mask.polygon(lower_river,fill=255)
for _ in range(180):
    x,y=rng.randrange(283,327),rng.randrange(340,480)
    line([(x,y),(x+rng.randint(1,8),y)],rng.choice(["#65a7a4","#589b9b","#3e7e88"]))
rect((265,398,348,419),"#675746")
rect((266,400,347,416),"#c5a475")
mask.rectangle((265,400,348,415),fill=0)
for x in range(267,347,6):
    rect((x,400,x+3,414),rng.choice(["#d9b786","#bf9a6b","#d2a474"]))
line([(265,399),(347,399)],"#ecd298",2)
for x in [267,288,321,342]:
    rect((x,395,x+2,402),"#765c45")
    rect((x,415,x+2,422),"#765c45")

# Sunny ridge. Low slate terraces, wind flowers and trail markers.
ridge_face=[(615,2),(839,0),(839,46),(813,57),(783,51),(749,69),(701,71),
            (664,69),(640,61),(612,39)]
poly(ridge_face,"#6e7b67")
mask.polygon(ridge_face,fill=255)
poly([(616,0),(836,0),(839,25),(802,29),(777,40),(739,37),(705,54),(671,51),(636,40)],"#a0a487")
line([(627,38),(675,53),(700,53),(744,39),(776,42),(804,31),(839,28)],"#c2b997",2)
for x,y,s in [(641,65,1),(680,66,1),(727,68,1),(758,70,2),(790,60,1),(820,52,1),(807,61,1),(639,101,1)]:
    rock(x,y,s)
rect((744,89,788,112),"#685c51")
rect((746,90,786,108),"#aa8b63")
for yy in range(92,109,3):
    line([(746,yy),(786,yy)],"#cba979")
rect((744,89,788,91),"#dfbd80")
for x in (746,756,777,785):
    rect((x,84,x+2,91),"#755e48")
line([(746,84),(787,84)],"#caa472")

# Orchard terracing, stone paths, fruit trees and an old storage house.
poly([(706,180),(802,176),(827,199),(833,310),(787,330),(723,316),(707,291)],"#74904f")
for y in (185,219,260,304):
    line([(700,y),(745,y-4),(791,y-5),(828,y+3)],"#a4a369",2)
for x,y,i in [(719,204,1),(756,194,2),(801,202,1),(726,246,0),(778,238,1),(809,257,2),
              (730,291,1),(776,284,0),(805,302,1),(665,298,2),(635,253,0)]:
    tree(x,y,i,fruit=True)
cabin(722,340,72,63,("#626354","#8b895d","#c5b986"))

# Shared seedbed and riverbank reeds.
rect((509,305,558,341),"#7d634d")
mask.rectangle((512,308,554,337),fill=255)
rect((511,307,556,339),"#bc9369")
for y in (312,321,330):
    rect((514,y,555,y+5),"#947253")
    line([(514,y),(555,y)],"#6a5a47")
for x,y in [(359,345),(362,458),(252,374),(244,431),(366,424),(225,459),(372,453),
            (408,417),(445,440),(468,393),(501,452),(530,431),(584,396),(589,463)]:
    for n in range(4):
        dx=rng.randint(-8,8)
        dy=rng.randint(6,12)
        line([(x+dx,y),(x+dx-2,y-dy)],rng.choice(["#5b8655","#4e7956","#acc07a"]))
        rect((x+dx-3,y-dy,x+dx-1,y-dy+2),"#cbb676")
for x,y,c in [(23,406,0),(55,449,2),(95,371,1),(108,454,2),(144,460,1),(189,477,0),
              (399,477,2),(434,478,0),(480,479,1),(549,477,2),(611,462,0),(643,479,1),
              (802,471,2),(828,444,1),(828,347,0),(827,168,2)]:
    tree(x,y,c)
for x,y in [(101,356),(229,342),(198,415),(224,454),(170,449),(364,366),(472,374),
            (490,418),(578,440),(647,362),(664,163),(708,146),(773,138),(806,143),(800,432)]:
    rock(x,y)
    for n in range(4):
        xx=x+rng.randrange(-12,14)
        yy=y+rng.randrange(-12,12)
        rect((xx,yy,xx+1,yy+1),rng.choice(["#dfba70","#e3d099","#e3a777"]))

line([(0,0),(839,0),(839,479),(0,479),(0,0)],"#354e45",2)
land.resize((1680,960), Image.Resampling.NEAREST).save(ASSETS/"valley.png", optimize=True)

# Static props are drawn after the ground, ordered by the position of their feet.
atlas = Image.new("RGBA", (144 * 6, 84 * ((len(props) + 5) // 6)))
entries = []
for idx,(sprite,x,y,feet) in enumerate(sorted(props,key=lambda item:item[3])):
    u,v=(idx%6)*144,(idx//6)*84
    w,h=sprite.size
    assert w<=144 and h<=84,(w,h)
    atlas.paste(sprite,(u,v))
    entries.append(f"  {{ u: {u}, v: {v}, x: {x}, y: {y}, width: {w}, height: {h}, feet: {feet} }}")
atlas.save(ASSETS/"valley-props.png",optimize=True)

# Feet need clearance, including mid-edge positions between tile centers.
for x,y,half,height in [(259,110,10,7),(410,110,8,5),(410,230,7,6),
                         (449,134,2,3),(474,134,2,3),(505,134,2,3),
                         (645,143,2,3),(695,143,2,3),(739,125,2,3)]:
    mask.rectangle((x-half,y-height,x+half,y+height),fill=255)
clearance=solids.filter(ImageFilter.MaxFilter(9))
def blocked(x,y):
    return clearance.getpixel((x,y)) != 0

links=[]
for row in range(24):
    flags=[]
    for col in range(42):
        x,y=col*20+10,row*20+10
        if not (0<col<41 and 0<row<23) or blocked(x,y):
            flags.append('0')
            continue
        value=16
        for i,(dx,dy) in enumerate(((-1,0),(1,0),(0,-1),(0,1))):
            if (0<col+dx<41 and 0<row+dy<23 and
                not any(blocked(x+dx*j,y+dy*j) for j in range(1,21))):
                value |= 1<<i
        flags.append('0123456789ABCDEFGHIJKLMNOPQRSTUV'[value])
    links.append("  '"+"".join(flags)+"'")
geometry = PROJECT/"entry/src/main/ets/engine/MapGeometry.ets"
geometry.write_text("// Generated by scripts/draw-map.py. Edit the source geometry there.\n"
    "export interface MapProp {\n"
    "  u: number; v: number; x: number; y: number; width: number; height: number; feet: number;\n"
    "}\n\nexport const MAP_LINKS: string[] = [\n"+",\n".join(links)+"\n];\n\n"
    "export const MAP_PROPS: MapProp[] = [\n"+",\n".join(entries)+"\n];\n",encoding="utf-8")

icon=Image.new("RGB",(32,32),"#638451")
i=ImageDraw.Draw(icon)
i.rectangle((16,0,24,31),fill="#458489")
i.rectangle((0,16,31,22),fill="#bd9967")
i.polygon([(3,13),(11,6),(19,13)],fill="#b87758")
i.rectangle((5,13,17,22),fill="#e5bc7b")
i.rectangle((9,16,13,22),fill="#765642")
i.ellipse((22,4,29,11),fill="#e9c479")
icon.resize((144,144),Image.Resampling.NEAREST).save(PROJECT/"AppScope/resources/base/media/app_icon.png")
