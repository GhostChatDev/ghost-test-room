#!/usr/bin/env python3
"""One recipe, two bodies: a pixel hero painted by code (kit/draw) and a 3D body with the same face, clothes and the very same moves.

    python3 tools/pictures/people.py people/mira.json game=../my-game                 -> game/hero_body.gd, then bake it as its first lines say
    python3 tools/pictures/people.py people/mira.json game=../my-game as=foe          -> game/foe_body.gd
    python3 tools/pictures/people.py people/mira.json game=../my-game look=mira.png at=idle:0,run:3      the solid one as a picture: move:step
    python3 tools/pictures/people.py people/mira.json game=../my-game glb=mira.glb                        and as a model for a 3D game (needs Blender: node tools/setup.mjs blender)
    python3.13 tools/pictures/figure/lighten.py mira.glb out.glb 9800                                      the same with fewer triangles: what a phone can paint

A recipe, all of it optional but the name:
    {"name": "Mira", "hair": "long", "hair_colour": "#8c4ad0", "eyes": "#3fae6a", "skin": "fair", "coat": "#2f7f8a", "lining": "#31405c", "trim": "#e4b050",
     "scarf": "#f4f1ea", "shirt": "#3e4068", "legs": "#3e4068", "boots": "#7c3c38", "cape": false, "skirt": false, "plates": false, "soft": true, "broad": 1.0, "weapon": "saber"}
hair: spiky, long, parted, hat, short, bun. skin: fair, warm, brown, dark. scarf: null for none. A colour is one "#rrggbb"; its shadows and lights follow by themselves (or give all five).
"""
import colorsys
import json
import os
import pathlib
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import arms

ROOT = pathlib.Path(__file__).resolve().parents[2]
FIRST = {"name": "Somebody", "hair": "spiky", "hair_colour": "#3f4f9e", "eyes": "#2f8fd8", "skin": "fair", "coat": "#dd6428", "lining": "#7c3040", "trim": "#a04c3c", "scarf": "#c9cfe2", "shirt": "#3e4068",
         "legs": "#3e4068", "boots": "#7c3c38", "cape": False, "skirt": False, "plates": False, "soft": False, "broad": 1.0, "weapon": "saber"}
SKIN = {"fair": ["#b4685c", "#dc9678", "#f6c2a0", "#ffdfc2", "#fff0e0"], "warm": ["#a45a4c", "#cc8464", "#eeb088", "#ffd2a6", "#ffe8cc"], "brown": ["#6a3430", "#94543e", "#bc7a54", "#dca074", "#f2c89c"],
        "dark": ["#3e2028", "#643630", "#8a5140", "#b07454", "#d49c74"]}


class No(Exception):
    pass


def ramp(colour, what="a colour"):
    """Five tones out of one: the shadows go to blue and are richer, the lights go to yellow and are paler."""
    if isinstance(colour, list) and len(colour) == 5:
        return colour
    if not (isinstance(colour, str) and len(colour) == 7 and colour[0] == "#" and all(c in "0123456789abcdefABCDEF" for c in colour[1:])):
        raise No(f'{what} is written like "#2f7f8a", not {json.dumps(colour)}')
    h, s, v = colorsys.rgb_to_hsv(*(int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    out = []
    for dark, rich, turn in ((0.36, 1.25, 0.075), (0.66, 1.15, 0.04), (1.0, 1.0, 0.0), (1.28, 0.78, -0.025), (1.5, 0.42, -0.045)):
        away = (((0.70 if turn > 0 else 0.14) - h + 0.5) % 1.0) - 0.5
        value = v * dark if dark <= 1 else 1 - (1 - v) * max(1 - (dark - 1) * 1.7, 0.08)
        out.append("#" + "".join(f"{round(255 * c):02x}" for c in colorsys.hsv_to_rgb((h + max(min(away, abs(turn)), -abs(turn))) % 1.0, min(s * rich, 1.0), min(max(value, 0.10), 1.0))))
    return out


def P(r, shape, rnd=2.4, **k):
    return dict(ramp=r, round=rnd, shape=shape, **k)


def eyes(col, soft=False, y=0.0, mouth='smile'):
    dark,mid,light=col; L='#1c1028'
    c={'L':L,'w':'#ffffff','D':dark,'I':mid,'i':light,'h':'#ffffff'}
    near=["LLLL","LwDD",".wIh",".iii"] if soft else ["LLLL",".wDD",".wIh",".iiI"]
    far=["LLL","wDL","wIh",".i."] if soft else ["LLL","wD.","wI.",".i."]
    out=[{'stamp':near,'at':[-0.6,y],'colours':c},{'stamp':far,'at':[4.9,y],'colours':c}]
    out+=[{'stamp':['n'],'at':[4.4,y+4.0],'colours':{'n':'#e0906e'}}]
    out+=[{'stamp':['mm'],'at':[3.2,y+5.9],'colours':{'m':'#a8453f'}}]
    if soft: out+=[{'stamp':['bb'],'at':[-0.8,y+3.9],'colours':{'b':'#f8a090'}}]
    return out

def face(): return [P('skin',[[-4.6,-4.4],[7.4,-4.6],[8.0,0.4],[7.9,3.4],[7.0,5.6],[5.4,6.9],[2.0,7.0],[-0.6,6.2],[-3.0,4.4],[-4.4,2.0]],3.0,lift=0.5,folds=[[[[-2,-2.0],[7.6,-2.2]],0.9,-0.34]])]
EAR=P('skin',[[-4.4,0.0],[-2.2,-0.4],[-1.9,2.4],[-3.4,3.4],[-4.6,2.0]],1.6,lift=0.1)

def shine(pts,w=0.8):
    return dict(ramp='hair',flat=0.95,seam=False,need=0.4,shape=pts)

# ---------- hair
def spiky():
    back=[P('hair',[[2,-9],[-6,-9.6],[-9.4,-5],[-12.6,0.6],[-9.2,0.6],[-11.6,5.0],[-7.6,4.4],[-8.0,8.6],[-4.6,6.6],[-1.4,7.4],[1,3]],3.4,lift=-0.34)]
    h=[P('hair',[[-1.8,-9.8],[-8.4,-8.6],[-13.0,-7.4],[-10.0,-5.2],[-13.4,-1.6],[-9.6,-1.8],[-10.4,2.6],[-6.8,0.6],[-4.6,-3]],3.0),
       P('hair',[[-3.6,-6.0],[-6.2,-1.0],[-6.0,3.2],[-4.4,7.6],[-2.8,3.6],[-2.2,0.0],[-1.0,-5.0]],2.2,lift=0.02),
       P('hair',[[5.0,-9.6],[8.8,-7.4],[10.4,-3.0],[9.2,1.6],[7.8,-0.6],[7.0,-2.6],[4.6,-5.2]],2.4,lift=0.1),
       P('hair',[[2.0,-10.6],[6.8,-8.2],[7.6,-3.6],[6.2,-0.4],[5.0,-3.0],[3.8,-0.8],[2.2,-3.4],[0.6,-8.0]],2.6,lift=0.1),
       P('hair',[[4.6,-10.4],[6.6,-13.2],[1.6,-12.0],[-0.4,-15.2],[-2.4,-12.0],[-7.2,-13.4],[-6.2,-10.0],[-6.6,-6.0],[-3.6,-3.0],[-2.4,0.8],[-0.6,-3.2],[1.0,0.0],[2.4,-4.2],[4.2,-7.0]],3.6,lift=0.04),
       shine([[-6.4,-7.4],[-3.8,-8.6],[-0.6,-8.0],[2.6,-8.4],[4.6,-7.2],[2.6,-7.0],[-0.4,-6.4],[-3.6,-7.2]])]
    return back,h,{},[]
def longhair():
    back=[P('hair',[[3,-9.6],[-6,-10],[-10,-5],[-10.6,2],[-9.4,9],[-4.6,10],[-1,8],[1,2]],3.8,lift=-0.32)]
    h=[P('hair',[[4.8,-9.8],[9.0,-7.0],[10.4,-2.0],[10.0,3.8],[8.8,7.4],[8.0,3.0],[7.4,-1.8],[5.0,-5.4]],2.4,lift=0.08),
       P('hair',[[-1.6,-11.0],[-7.4,-9.8],[-10.4,-5.0],[-10.0,1.0],[-8.8,6.0],[-6.0,5.0],[-3.6,1.0],[-3.0,-5]],3.4,lift=-0.02,folds=[[[[-6.0,-8.0],[-7.4,3.0]],0.4,-0.5]]),
       P('hair',[[-3.6,-6.4],[-5.4,-1.0],[-5.4,5.0],[-4.6,11.6],[-2.8,10.0],[-2.0,4.0],[-2.0,0.0],[-1.0,-5.4]],2.0,lift=0.06),
       P('hair',[[1.0,-11.2],[6.2,-9.4],[8.4,-4.6],[7.4,-0.8],[6.0,-1.6],[5.2,-0.4],[3.6,-1.8],[2.4,-5]],2.8,lift=0.08),
       P('hair',[[3.4,-11.0],[0.6,-11.8],[-3.8,-11.4],[-6.0,-8.0],[-4.0,-4.0],[-2.6,-0.4],[-1.0,-1.8],[0.6,-0.2],[2.0,-1.8],[3.2,-0.8],[3.4,-5.0],[2.6,-8.0]],3.2,lift=0.04),
       P('hair',[[-0.6,-11.2],[0.4,-14.6],[3.4,-15.4],[1.6,-13.6],[1.2,-11.2]],1.2),
       shine([[-6.6,-6.6],[-3.8,-8.0],[-0.4,-7.4],[3.0,-8.0],[6.4,-6.4],[3.2,-6.6],[-0.2,-5.8],[-3.8,-6.6]]),
       P('gold',[[-6.6,-8.6],[-9.4,-11.4],[-10.2,-7.6],[-7.2,-6.8]],1.4,lift=0.1),P('gold',[[-6.4,-8.0],[-3.8,-11.0],[-3.0,-7.4],[-5.8,-6.4]],1.4,lift=0.1)]
    cloth={'mane':{'on':'head','at':[-6.6,3.0],'long':34.0,'pieces':4,'weight':1.3,'out':[-0.55,1.0],'stiff':0.16}}
    g=[('mane',{'on':'mane','parts':[dict(ramp='hair',ribbon=[4.6,5.4,5.4,4.0,1.0],round=3.4,lift=-0.1,folds=[[0.35,-0.45],[-0.3,-0.4]])]})]
    return back,h,cloth,g
def parted():
    back=[P('hair',[[2,-9],[-6,-9.6],[-9.6,-4],[-9.8,2.4],[-7.6,7.0],[-4.0,6.4],[-1,5]],3.4,lift=-0.34)]
    h=[P('hair',[[-3,-10.6],[6,-10.6],[8.4,-6],[5.4,-2.6],[4.2,-0.6],[2.8,-3.6],[1.6,-1.4],[0.2,-4.2],[-3,-4]],2.8,lift=-0.12),
       P('hair',[[-0.6,-10.8],[-6.6,-10.2],[-10.2,-6.0],[-10.4,-0.8],[-8.6,3.4],[-6.2,2.0],[-4.0,-2.0]],3.4),
       P('hair',[[-3.4,-6.0],[-5.4,-1.4],[-5.2,2.8],[-3.6,5.8],[-2.4,2.4],[-1.8,-1.6],[-0.8,-5.0]],2.0,lift=0.02),
       P('hair',[[2.0,-10.6],[6.6,-10.4],[10.2,-6.4],[10.6,-1.4],[9.0,3.2],[8.0,0.4],[6.8,-3.0],[4.0,-5.8],[2.0,-7.6]],2.8,lift=0.08),
       P('hair',[[3.0,-10.4],[0.0,-12.4],[-4.0,-11.6],[-6.6,-8.2],[-5.0,-4.0],[-2.8,-0.6],[-1.2,-3.4],[1.0,-5.6],[2.8,-7.6]],3.0,lift=0.06),
       P('hair',[[1.6,-11.0],[3.6,-13.8],[6.4,-13.0],[4.4,-12.2],[3.4,-10.0]],1.2),
       shine([[-6.4,-7.2],[-3.8,-8.4],[-0.8,-8.2],[-3.6,-7.0]]),shine([[4.6,-8.4],[7.4,-6.6],[8.6,-4.4],[6.6,-5.8]])]
    return back,h,{},[]
def hatted():
    back=[P('hair',[[2,-8],[-6,-8],[-9.4,-3],[-9.4,3],[-6.0,7.0],[-2,6]],3.4,lift=-0.3)]
    h=[P('hair',[[-2.0,-8.0],[-8.6,-6.6],[-9.4,-0.6],[-7.4,4.0],[-5.0,2.0],[-3.4,-2.0]],3.0),
       P('hair',[[-3.4,-6.0],[-5.2,-1.0],[-5.2,4.6],[-4.0,9.6],[-2.6,4.6],[-2.0,0.0],[-1.0,-5.0]],2.0,lift=0.06),
       P('hair',[[5.0,-7.0],[8.8,-6.0],[9.8,-1.6],[9.0,4.4],[7.8,0.8],[7.0,-2.0]],2.2,lift=0.08),
       P('hair',[[-3.0,-7.0],[7.4,-7.0],[7.0,-2.4],[5.6,-0.4],[4.4,-2.6],[2.4,-0.2],[1.0,-2.6],[-1.4,0.2],[-3.0,-3.0]],2.6,lift=0.1),
       P('straw',[[-15.4,-2.8],[-6.0,-10.6],[0.4,-16.0],[7.0,-10.8],[15.8,-4.0],[14.4,-2.6],[4.0,-5.2],[-5.0,-4.6],[-14.2,-1.6]],3.4,lift=0.05,folds=[[[[-1.0,-14.5],[-9.0,-5.4]],0.5,-0.35],[[[0.6,-14.5],[0.0,-4.6]],0.5,-0.35],[[[2.0,-14.5],[9.0,-5.0]],0.5,-0.35]])]
    cloth={'mane':{'on':'head','at':[-7.4,1.0],'long':32.0,'pieces':4,'weight':1.2,'out':[-0.8,0.8],'stiff':0.14}}
    g=[('mane',{'on':'mane','parts':[dict(ramp='hair',ribbon=[1.8,3.6,3.8,2.8,0.6],round=3.0,lift=0.08,folds=[[0.3,-0.4]])]})]
    return back,h,cloth,g

HAIR=dict(spiky=spiky,long=longhair,parted=parted,hat=hatted)


def short():
    back, h, cloth, g = spiky()
    return back, [q for i, q in enumerate(h) if i != 0], cloth, g


def bun():
    back, h, cloth, g = parted()
    return back + [P('hair', [[-7.0, -12.0], [-11.4, -13.6], [-14.2, -10.6], [-12.6, -6.8], [-8.6, -6.6]], 3.4, lift=-0.04)], h, cloth, g


HAIR.update(short=short, bun=bun)


def drawn(p):
    """The words of kit/draw for this person."""
    hair, skirt, cape, scarf, guard, wide, soft = p["hair"], p["skirt"], p["cape"], p["scarf"] is not None, p["plates"], p["broad"], p["soft"]
    bones = {}
    r = {"coat": ramp(p["coat"], "coat"), "lining": ramp(p["lining"], "lining"), "trim": ramp(p["trim"], "trim"), "hair": ramp(p["hair_colour"], "hair_colour"), "skin": SKIN[p["skin"]], "shirt": ramp(p["shirt"], "shirt"),
         "legs": ramp(p["legs"], "legs"), "boot": ramp(p["boots"], "boots"), "gold": ["#7a3a1c", "#c07a2c", "#f0b848", "#ffe28a", "#fff6cc"], "steel": ["#1d2a5e", "#3f6fb8", "#86c4ec", "#dcf6ff", "#ffffff"]}
    r["sash"] = ramp(p["scarf"], "scarf") if scarf else r["trim"]
    if hair == "hat":
        r["straw"] = ramp(p.get("hat", "#c8963c"), "hat")
    eye = ramp(p["eyes"], "eyes")
    eye = (eye[1], eye[2], eye[3])
    back,h,cl,hg=HAIR[hair]()
    b={'thigh':19.0,'shin':18.5,'upper':10.5,'lower':10.5,'neck':[0.4,-16.5],'shoulder_n':[-1.8,-13.6],'shoulder_f':[2.8,-13.8],'head':9.2,'head_size':1.1,'reach':45.0}; b.update(bones)
    cloth={}
    if scarf: cloth.update({'sash':{'on':'trunk','at':[-3.4,-15.2],'long':28.0,'pieces':4,'weight':1.2,'out':[-1.0,0.35],'stiff':0.08},'sash_end':{'on':'trunk','at':[-2.8,-15.8],'long':19.0,'pieces':3,'weight':1.0,'out':[-1.0,0.0],'stiff':0.10}})
    if cape: cloth['tails']={'on':'trunk','at':[-4.0,-13.0],'long':38.0,'pieces':3,'weight':2.4,'out':[-0.5,1.0],'stiff':0.30}
    else: cloth.update({'tails':{'on':'trunk','at':[-3.0,-1.6],'long':28.0,'pieces':2,'weight':8.0,'out':[0.4,1.0],'stiff':0.5},'under':{'on':'trunk','at':[1.8,-1.0],'long':25.0,'pieces':2,'weight':8.0,'out':[0.8,1.0],'stiff':0.5}})
    cloth.update(cl)
    g={}
    if scarf:
        g['sash']={'on':'sash','parts':[dict(ramp='sash',ribbon=[1.8,2.4,2.8,2.8,1.4],round=2.4,lift=0.04,folds=[[0.6,-0.3]])]}
        g['sash_end']={'on':'sash_end','parts':[dict(ramp='sash',ribbon=[1.6,2.0,2.2,1.2],round=2.2,lift=-0.35)]}
    for k,v in hg: g[k]=v
    g['tails']={'on':'tails','parts':[dict(ramp='lining' if cape else 'coat',ribbon=[3.6,5.6,7.4,7.8] if cape else [3.2,5.4,6.8],round=5.0,folds=[[0.3,-0.45],[-0.45,-0.3]])]}
    if not cape: g['under']={'on':'under','parts':[dict(ramp='lining',ribbon=[2.8,4.4,5.2],round=4.4,folds=[[0.3,-0.3]])]}
    g['upper']={'on':'upper','parts':[dict(ramp='coat',limb=[3.1,2.7,0.3],round=2.6)]}
    g['lower']={'on':'lower','parts':[dict(ramp='coat',limb=[2.7,3.5,0.0],round=2.6),P('trim',[[7.2,-3.6],[9.6,-3.5],[9.6,3.5],[7.2,3.6]],1.8)]}
    g['hand']={'on':'hand','parts':[P('skin',[[-2.2,-1.8],[2.0,-1.8],[2.6,-0.4],[2.2,1.4],[-2.0,1.8]],2.0,lift=0.25)]}
    g['thigh']={'on':'thigh','parts':[dict(ramp='legs',limb=[3.9*wide,3.1,0.5],round=3.2)]}
    g['foot']={'on':'foot','parts':[P('boot',[[-3.2,-3.0],[1.6,-3.2],[4.6,-1.4],[7.4,0.0],[8.0,2.9],[-3.0,2.9],[-3.6,0.4]],2.6,lift=0.08)]}
    g['shin']={'on':'shin','parts':[P('legs',[[-2.0,-3.0],[3.0,-3.4],[9.0,-2.9],[9.0,2.4],[2.6,2.9],[-2.0,3.0]],2.8),P('boot',[[7.4,-3.1],[1,1,-2.6],[1,1,2.6],[7.4,2.8]],2.6),P('trim',[[6.0,-4.0],[8.8,-4.1],[8.8,3.8],[6.0,3.7]],1.8,lift=0.1)]}
    g['trunk']={'on':'trunk','parts':[P('skin',[[-2.0,-22.5],[3.6,-22.5],[3.8,-14],[-2.0,-14]],2.4,lift=-0.12),P('shirt',[[-3.6,-15.0],[3.4,-15.4],[5.0,-11.0],[3.6,-5.4],[4.4,0],[4.6,3.4],[0.6,4.2],[-3.8,3.0],[-3.4,-5]],4.4),P('gold',[[-3.6,-4.2],[4.0,-4.6],[4.4,-2.4],[-3.6,-2.0]],1.4)]}
    if skirt:
        g['skirt']={'on':'trunk','parts':[P('shirt',[[-3.8,-3.4],[4.2,-3.8],[6.2,1.6],[9.6,10.6,-0.4,0],[6.0,12.2,-0.5,0],[2.0,11.2,-0.5,0],[-2.0,12.4,-0.6,0],[-6.8,10.8,-0.6,0],[-5.2,2.0]],4.4,folds=[[[[-1.0,0],[-2.2,11]],0.6,-0.55],[[[2.8,0],[4.8,11]],0.6,-0.55]]),P('gold',[[-4.0,-4.8],[4.4,-5.2],[4.8,-2.6],[-4.0,-2.2]],1.4)]}
    g['coat']={'on':'trunk','parts':[P('coat',[[-4.8,-14.2],[-1.0,-16.2],[1.8,-15.6],[2.4,-10.6],[0.6,-5.4],[1.6,1.4],[-1.2,2.6],[-5.4,1.6],[-3.8,-5.4],[-5.0,-9.6]],4.6,folds=[[[[-1.0,-11],[-1.8,-3]],0.6,-0.4]]),P('coat',[[4.0,-15.0],[5.9,-12.2],[4.8,-5.4],[6.2,1.6],[4.4,1.8],[3.2,-5.2],[4.2,-10.6]],2.0,lift=0.15)]}
    if guard: g['guard']={'on':'upper_n','parts':[P('coat',[[-3.6,-4.4],[2.4,-5.4],[5.8,-3.4],[6.0,3.2],[2.0,4.6],[-3.4,3.8]],4.2,lift=0.14),P('gold',[[4.8,-4.0],[6.4,-3.4],[6.6,3.4],[5.0,3.8]],1.2)]}
    g['collar']={'on':'trunk','parts':[P('sash',[[-5.0,-18.0],[-2.4,-19.2],[1.0,-17.4],[4.8,-18.4],[6.2,-16.0],[4.6,-13.4],[0.6,-12.4],[-4.0,-13.2],[-5.8,-15.4]],2.8,lift=0.06,folds=[[[[-3.8,-15.8],[1.0,-14.4],[5.2,-15.6]],0.5,-0.4]])]}
    g['hair_b']={'on':'head','parts':back}
    g['head']={'on':'head','parts':face()+[EAR]+h}
    g['eyes']={'on':'head','parts':eyes(eye,soft)}
    if hair=='hat':      # the hat lies over the lashes
        hat=g['head']['parts'].pop(); g['hat']={'on':'head','parts':[hat]}
    g['weapon']={'on':'weapon','parts':[P('boot',[[-6.5,-1.4],[3,-1.4],[3,1.4],[-6.5,1.4]],1.8),dict(ramp='gold',round=1.8,shapes=[{'circle':[-7.6,0,1.9]}]),P('steel',[[3,-1.7],[16,-2.0],[31,-3.2],[38,-4.2],[45,1.2],[30,2.2],[14,1.6],[3,1.7]],2.6,lift=0.2),P('gold',[[1.6,-3.8],[3.6,-3.8],[3.6,3.8],[1.6,3.8]],1.8)]}
    o=(['sash_end','sash'] if scarf else [])+(['mane'] if 'mane' in cloth else [])+(['tails'] if cape else ['under'])+['hair_b','upper_f','lower_f','hand_f','thigh_f','foot_f','shin_f','trunk','thigh_n','foot_n','shin_n']+(['skirt'] if skirt else [])+([] if cape else ['tails'])+['coat','collar','head','eyes']+(['hat'] if hair=='hat' else [])+['weapon','upper_n']+(['guard'] if guard else [])+['lower_n','hand_n']
    return {"line": "#24102c", "touch": "#fffaf0", "head_still": {"at": 4, "till": 30, "step": 45, "px": [0.16, 0.97], "lies": [-48, 66]}, "bones": b, "ramps": r, "order": o, "cloth": cloth, "groups": g}


MOVES = "idle,run,start,turn,skid,jump,apex,fall,land,land_hard,crouch,wall_slide,dash,dash_end,hurt,ko,sword_1,sword_2,sword_3,sword_up,sword_air,sword_air_2,sword_air_3,sword_down,sword_final,turn_away,turned,slip_past,flung_down,lift_light,in_light,stab,stab_far,flick_1,flick_2,mow,hook_in"


def blender():
    """A Python that has Blender: what `node tools/setup.mjs blender` has put here."""
    home = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share") / "remi-tools"
    found = sorted(home.glob("blender-*/bpy"))
    if not found:
        raise No("the solid one needs Blender, once: node tools/setup.mjs blender")
    return ["python3.13", "-B"], {**os.environ, "PYTHONPATH": str(found[-1].parent)}


def main(words):
    o = dict(w.split("=", 1) for w in words if "=" in w)
    files = [w for w in words if "=" not in w]
    if len(files) != 1 or "game" not in o:
        print(__doc__)
        return 2
    try:
        p = json.loads(pathlib.Path(files[0]).read_text(encoding="utf-8"))
        odd = set(p) - set(FIRST) - {"hat", "says"}
        if odd:
            raise No(f'nobody knows {", ".join(sorted(odd))}; there are {", ".join(FIRST)}, hat')
        p = {**FIRST, **p}
        for key, of in (("hair", HAIR), ("skin", SKIN)):
            if p[key] not in of:
                raise No(f'{key} is one of {", ".join(of)}, not {p[key]}')
        body, game = drawn(p), pathlib.Path(o["game"])
    except (No, ValueError) as no:
        print(f"PEOPLE: {files[0]}: {no}")
        return 1
    who = o.get("as", "hero")
    body["groups"]["weapon"]["parts"] = []                     # empty hands: the weapon is laid into them (game/arm.gd)
    row = lambda v: "{\\n".replace("\\n", "\n") + ",\n".join(f"\t\t{json.dumps(a)}: {json.dumps(c)}" for a, c in v.items()) + "}"
    lines = [f"\t{json.dumps(k)}: {row(v) if isinstance(v, dict) and k != 'head_still' else json.dumps(v)}" for k, v in body.items()]
    own = '\t"own_moves": GameMoves.ALL, "own_poses": GameMoves.POSES,\n' if (game / "game/moves.gd").exists() else ""
    text = f"""extends RefCounted
## {p["name"]}, made by tools/pictures/people.py from {pathlib.Path(files[0]).name}. Change the recipe and make it again, or go on by hand from here. Then bake:
##   godot --headless -s kit/draw/tools/draw.gd -- body=res://game/{who}_body.gd out=res://art/{who}

const BODY: Dictionary = {{
{own}""" + ",\n".join(lines) + "}\n"
    solid = {k: o[k] for k in ("look", "glb") if k in o}
    if not solid:
        (game / f"game/{who}_body.gd").write_text(text, encoding="utf-8")
        print(f"PEOPLE: {game}/game/{who}_body.gd")
        return 0
    try:
        python, env = blender()
    except No as no:
        print(f"PEOPLE: {no}")
        return 1
    with tempfile.TemporaryDirectory(dir=game) as desk:        # Godot says how the bones lie; it needs the body inside of the game for that
        at = pathlib.Path(desk)
        (at / "body.gd").write_text(text, encoding="utf-8")
        r = subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "-s", "kit/draw/tools/bones.gd", "--", f"body=res://{at.name}/body.gd", f"out={(at / 'bones.json').resolve()}", "clips=" + o.get("clips", MOVES)], cwd=game, capture_output=True, text=True, timeout=120)
        if not (at / "bones.json").exists():
            print("PEOPLE: the bones did not come:\n" + (r.stdout + r.stderr)[-800:])
            return 1
        r = subprocess.run([*python, str(ROOT / "tools/pictures/figure/person.py"), files[0], str((at / "bones.json").resolve()), *(f"{k}={pathlib.Path(v).resolve()}" for k, v in solid.items()),
                            *(f"{k}={o[k]}" for k in ("at", "px", "across", "ground", "faces") if k in o)], env=env, capture_output=True, text=True, timeout=600)
        said = [w for w in r.stdout.splitlines() if w.startswith("PERSON:")]
        print("\n".join(said) if r.returncode == 0 else r.stderr[-1200:])
        return r.returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
