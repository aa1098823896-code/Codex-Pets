"""Independent verification of both v2 layouts. No reference bitmaps or model operations."""
from pathlib import Path
from PIL import Image, ImageDraw
import json,hashlib
ROOT=Path(__file__).resolve().parents[1]
q=ROOT/'QA'/'图集'
out=[]
for actor in sorted((ROOT/'宠物包'/'当前版').glob('*-*')):
    key=actor.name
    sheet=Image.open(actor/'spritesheet.webp').convert("RGBA")
    other=Image.open(ROOT/'宠物包'/'经典版'/key/'spritesheet.webp').convert("RGBA")
    assert sheet.size==other.size==(1536,2288)
    def tile(im,r,c):
        return im.crop((192*c,208*r,192*(c+1),208*(r+1)))
    rowcount=[6,8,8,4,5,8,6,6,6,8,8]
    cell=tile(sheet,0,0)
    assert cell.tobytes()==tile(other,0,6).tobytes()
    for r,n in enumerate(rowcount):
        for c in range(8):
            s,o=tile(sheet,r,c),tile(other,r,c)
            assert bool(s.getbbox())==(c<n)
            assert bool(o.getbbox())==((r==0 and c==6) or c<n)
            if r or c!=6: assert s.tobytes()==o.tobytes()
            if c<n and key.endswith('pixel'):
                assert s.resize((96,104),Image.Resampling.NEAREST).resize(s.size,Image.Resampling.NEAREST).tobytes()==s.tobytes()
                assert set(s.getchannel("A").tobytes())=={0,255}
    cv=json.loads((q/key/'continuity.json').read_text())
    border=[]
    for check in cv['alphaHoles']:
        j=round(float(check['direction'])/22.5)
        a=tile(sheet,9+j//8,j%8).getchannel('A')
        # Label all fully clear pixels reachable by a four-way path to the border.
        mask=a.point(lambda x: 255 if x>0 else 0)
        ImageDraw.floodfill(mask,(0,0),128)
        for hole in check['holes']:
            y=hole['row']
            line=list(mask.crop((0,y,192,y+1)).tobytes())
            reported=hole['transparentPixels']
            border.append(dict(heading=check['direction'],row=y,reported=reported,enclosed=line.count(0)))
    data=json.loads((q/key/'key.json').read_text())['pairs']
    scores=[]
    for file in ['blind-a','blind-b','blind-c','vote']:
        decisions={p['pair']:p for p in json.loads((q/key/(file+'.json')).read_text())['pairs']}
        correct=sum(decisions[p['pair']][k]==p[k]['expected_direction'] for p in data for k in 'AB')
        scores.append(correct)
        assert correct==2*len(data)
    both=[]
    for layout in ['当前版','经典版']:
        path=ROOT/'宠物包'/layout/key
        assert json.loads((path/'pet.json').read_text())['id']==key
        assert json.loads((q/key/(layout+'-validate.json')).read_text())['ok']
        f=path/'spritesheet.webp'
        both.append({'layout':layout,'bytes':f.stat().st_size,'sha256':hashlib.sha256(f.read_bytes()).hexdigest()})
    out.append(dict(id=key,slots=[73,74],versions=both,reviewed_rows=border,
                    continuity_notes=cv['warnings'],direction_scores=scores))
    print(key,'reviewed rows',len(border),'true enclosed pixels on these rows',sum(b['enclosed'] for b in border),'directions',scores)
(q/'atlas-audit.json').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')
