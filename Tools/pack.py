"""Pack native Metal renders into current and classic v2 layouts. No drawings are loaded."""
from pathlib import Path
from PIL import Image, ImageChops
import hashlib, json, sys, os, subprocess, shutil
from concurrent.futures import ThreadPoolExecutor
ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT/"宠物包"
QA = ROOT/"QA"
BUILD = ROOT/"Build"
PYTHON = sys.executable
CLASSIC = Path.home()/".codex/skills/hatch-pet/scripts"
CURRENT = next((Path.home()/".codex/plugins/cache/openai-curated-remote/work-pets").glob("*/skills/create-pet/scripts"),None)
ACTORS={"taotaoyun":("桃桃云","一只粉白的云朵小精灵，圆眼、眨眼和桃心肚皮。"),
        "lanrongjie":("蓝绒结","蓝色六瓣云团，亮着青色的代码表情，胸前藏了一颗星。"),
        "moheng":("墨衡","一只玄色小獬豸，玉目金眉、朱角云尾，胸前挂着一枚方印。")}
COUNTS=[6,8,8,4,5,8,6,6,6,8,8]
SKINS={"pixel":"像素","toy":"立体"}
def dump(dest, obj):
    dest.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+"\n")
def sha(dest):
    return hashlib.sha256(dest.read_bytes()).hexdigest()
def open_rgba(path):
    with Image.open(path) as im: return im.convert("RGBA")
def cell(im,r,c):
    return im.crop((c*192,r*208,c*192+192,r*208+208))
def run_validator(folder, prog, filename, outfile, *extra):
    if folder is None or not (folder/prog).is_file(): return None
    sub=subprocess.run([PYTHON,str(folder/prog),str(filename),"--json-out",str(outfile),*extra],
        capture_output=True,text=True)
    if sub.returncode!=0: raise RuntimeError(sub.stdout[:1500]+sub.stderr[:1500])
    obj=json.loads(outfile.read_text())
    if "file" in obj:
        obj["file"]=filename.relative_to(ROOT).as_posix()
        dump(outfile,obj)
    return obj
def check(im, label, pixel):
    checks=[]
    for r,n in enumerate(COUNTS):
        seen=set()
        for c in range(8):
            frame=cell(im,r,c)
            a=frame.getchannel("A")
            bounds=a.getbbox()
            if c>=n:
                assert not bounds,(label,"unused",r,c)
                continue
            assert bounds,(label,"empty",r,c)
            margin=min(bounds[0],bounds[1],192-bounds[2],208-bounds[3])
            if margin<1: raise ValueError((label,"touching border",r,c,bounds))
            colors=frame.getcolors(192*208)
            if pixel:
                assert all(col[3] in (0,255) for _,col in colors)
                tiny=frame.resize((96,104),Image.Resampling.NEAREST)
                assert tiny.resize((192,208),Image.Resampling.NEAREST).tobytes()==frame.tobytes()
            h=hashlib.sha256(frame.tobytes()).hexdigest()
            seen.add(h)
            checks.append(dict(row=r,col=c,box=bounds,margin=margin,colors=len(colors),sha256=h))
        if len(seen)<min(3,n): raise RuntimeError((label,r,"motion too static",len(seen)))
    looks=checks[-16:]
    assert len(set(i["sha256"] for i in looks))==16,(label,"duplicated gaze")
    jump=[i["box"][3] for i in checks if i["row"]==4]
    assert max(jump)-min(jump)>=15 and abs(jump[-1]-checks[0]["box"][3])<=4,(label,jump)
    return dict(ok=True,minimum_margin=min(i["margin"] for i in checks),jump=jump,unique_gazes=16,checks=checks)
def pack(which):
    skin,actor=which
    name,desc=ACTORS[actor]
    if skin=="toy":desc=desc.replace("桃心肚皮","柔软的短手短脚")
    label=name+" · "+SKINS[skin]
    key=actor+"-"+skin
    src=BUILD/"atlas"/skin/actor
    report=QA/"图集"/key
    report.mkdir(parents=True,exist_ok=True)
    old=Image.new("RGBA",(1536,2288))
    for i,n in enumerate(COUNTS):
        strip=open_rgba(src/f"row-{i}.png")
        assert strip.size==(1536,208)
        old.paste(strip,(0,i*208))
    old.paste((0,0,0,0),(0,0,*old.size),old.getchannel("A").point(lambda a: 255 if a==0 else 0))
    # The classic neutral slot is the same pose as the first idle cell.
    # Reuse its bytes to avoid a subpixel difference from MSAA at a new X origin.
    old.paste(cell(old,0,0),(6*192,0))
    normal=old.copy()
    normal.paste((0,0,0,0),(6*192,0,7*192,208))
    info=check(normal,label,skin=="pixel")
    dump(report/"frames.json",info)
    sheet=Image.new("RGBA",normal.size,(224,231,240,255))
    sheet.alpha_composite(normal)
    sheet.convert("RGB").resize((768,1144),Image.Resampling.NEAREST if skin=="pixel" else Image.Resampling.LANCZOS).save(report/"动作.png")
    sheet.crop((0,9*208,1536,11*208)).convert("RGB").save(report/"环视.png")
    versions=[]
    for classic,im,folder,tools in [(False,normal,"当前版",CURRENT),(True,old,"经典版",CLASSIC)]:
        dest=ARCHIVE/folder/key
        dest.mkdir(parents=True,exist_ok=True)
        image=dest/"spritesheet.webp"
        im.save(image,lossless=True,quality=100,method=4,exact=True)
        back=open_rgba(image)
        assert im.getchannel("A").tobytes()==back.getchannel("A").tobytes()
        assert im.convert("RGB").tobytes()==back.convert("RGB").tobytes(),(key,"unintended change")
        v=run_validator(tools,"validate_atlas.py",image,report/(folder+"-validate.json"),"--require-v2")
        if v:assert v["ok"] and len(v["cells"])==88
        desc0=desc if skin=="pixel" else desc.replace("小精灵","小绒偶")
        dump(dest/"pet.json",dict(id=key,displayName=label,description=desc0,spriteVersionNumber=2,spritesheetPath=image.name))
        versions.append(dict(layout=folder,validated=bool(v),bytes=image.stat().st_size,sha256=sha(image)))
        if not classic:
            cv=run_validator(tools,"measure_direction_continuity.py",image,report/"continuity.json")
    result=dict(key=key,name=label,editions=versions,jump=info["jump"],margin=info["minimum_margin"],
                continuity_warnings=len(cv["warnings"]) if cv else None)
    print(key,info["jump"],info["minimum_margin"],versions[0]["bytes"],"bytes",result["continuity_warnings"],"continuity notes",flush=True)
    return result
if __name__=="__main__":
    with ThreadPoolExecutor(max_workers=3) as executor:
        out=list(executor.map(pack,[(s,a) for s in SKINS for a in ACTORS]))
    dump(QA/"图集"/"summary.json",out)
