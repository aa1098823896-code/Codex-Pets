"""Create playable QA loops directly from the final exported bytes."""
from pathlib import Path
from PIL import Image
import hashlib,json
ROOT=Path(__file__).resolve().parents[1]
deltas=[[280,110,110,140,140,320],[120]*7+[220],[120]*7+[220],[140]*3+[280],
        [140]*4+[280],[140]*7+[240],[150]*5+[260],[120]*5+[220],[150]*5+[280]]
names=["待机","右跑","左跑","挥手","跳跃","沮丧","等待","开工","检查"]
seq=[[(r,c,d) for c,d in enumerate(t)] for r,t in enumerate(deltas)]
look=[(0,0,600)]+[(9+j//8,j%8,180) for j in range(16)]
def render(actors,frames,dest):
    images=[]
    for r,c,ms in frames:
        image=Image.new("RGB",(192*len(actors),208),(227,234,246))
        for i,a in enumerate(actors):
            cell=a.crop((c*192,r*208,(c+1)*192,(r+1)*208))
            image.paste(cell,(i*192,0),cell)
        images.append(image)
    images[0].save(dest,format="GIF",save_all=True,append_images=images[1:],
        duration=[f[2] for f in frames],loop=0,disposal=1,optimize=True)
    with Image.open(dest) as loop:
        assert loop.n_frames>=3 and loop.info["loop"]==0
def main():
    all_frames=sum(seq,[])
    for mode in ["pixel","toy"]:
        plates=[]
        for actor in ["taotaoyun","lanrongjie","moheng"]:
            key=actor+"-"+mode
            d=ROOT/'QA'/'图集'/key/'循环'
            d.mkdir(parents=True,exist_ok=True)
            source=ROOT/"宠物包"/"当前版"/key/"spritesheet.webp"
            a=Image.open(source).convert('RGBA')
            plates.append(a)
            for r,row in enumerate(seq):render([a],row,d/f"{r+1:02d}-{names[r]}.gif")
            render([a],look,d/'10-环视.gif')
            render([a],seq[0]+seq[4]+seq[0],d/'11-起跳落地.gif')
            render([a],all_frames,d/'12-全部动作.gif')
            (d/"来源.json").write_text(json.dumps({"key":key,"sha256":hashlib.sha256(source.read_bytes()).hexdigest(),
                "frames":sum(map(len,seq)),"durations":deltas},indent=2))
        label="像素" if mode=="pixel" else "立体"
        render(plates,seq[0]+seq[3]+seq[4]+seq[0],ROOT/'QA'/f"{label}图集预览.gif")
        render(plates,all_frames+look,ROOT/'QA'/f"{label}图集全动作.gif")
if __name__=="__main__":main()
