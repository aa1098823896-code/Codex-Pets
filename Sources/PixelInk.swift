import Foundation
import simd

// 墨衡 · 方寸守印. A separate 1× pixel drawing, composed from authored clusters.
// The articulated poses are shared with the lacquer figure. No mesh, texture,
// screenshot, antialiasing or quantization participates in this renderer.
private enum Lacquer {
    // Ink, smoky blue, old gold, cinnabar and jade. Shadows use the same 25 swatches.
    static let key = Array("01234567ABCDEFmrspqutjklw".utf8)
    static let ramp: [Int] = [
        0x0B0D19, 0x14182A, 0x20283B, 0x303E51,
        0x475B6A, 0x677F88, 0x93A9A9, 0xCCDDD0,
        0x602D29, 0x995025, 0xD88132, 0xFFB94E, 0xFFE28B, 0xFFF3C6,
        0x481932, 0x871D32, 0xCB352E, 0xFF6848, 0xFFAF75,
        0x074457, 0x08877F, 0x29DAB0, 0x8EFFCF, 0xCBFFF0, 0xFFFDF0
    ]
    static let dark: [Int] = [
        0,0,1,2,3,4,5,6, 1,8,9,10,11,12, 0,14,15,16,17, 1,19,20,21,22,23
    ]
    static let index: [Int] = {
        var map = [Int](repeating:-1,count:128)
        for (i,byte) in key.enumerated() { map[Int(byte)] = i }
        return map
    }()
    static let edge = ramp[0]
    static let black = ramp[1]
    static let shadow = ramp[2]
    static let slate = ramp[3]
    static let blue = ramp[4]
    static let steel = ramp[5]
    static let bright = ramp[6]
    static let rust = ramp[8]
    static let amber = ramp[9]
    static let copper = ramp[10]
    static let gold = ramp[11]
    static let lemon = ramp[12]
    static let ivory = ramp[13]
    static let garnet = ramp[14]
    static let rose = ramp[16]
    static let jade = ramp[21]
    static let mint = ramp[22]
    static let white = ramp[24]
}

private typealias LC = Lacquer
private typealias Cell = SIMD2<Int>
@inline(__always) private func whole(_ n:Float)->Int { Int(n.rounded()) }
@inline(__always) private func at(_ v:V)->Cell { Cell(whole(v.x),whole(v.y)) }

// A stamp is a tiny material-index tile. The only transforms are integral steps.
// Two integer shears preserve contiguous one-pixel outlines when a head tilts.
private struct InkStamp {
    let w:Int, h:Int
    let indices:[Int]
    init(_ rows:[String]) {
        let width=rows.map { $0.utf8.count }.max()!
        let height=rows.count
        var ix=[Int](repeating:-1,count:width*height)
        for (row,text) in rows.enumerated() {
            for (x,c) in text.utf8.enumerated() {
                let i=LC.index[Int(c)]
                precondition(i>=0 || c==46)
                ix[row*width+x]=i
            }
        }
        w=width; h=height; indices=ix
    }
    func paint(_ g:PixelGrid, _ pos:Cell, face:Int=1, width:Int=0, height:Int=0,
               tilt:Float=0, slant:Float=0, shade:Bool=false) {
        let sx = width==0 ? w:width, sy=height==0 ? h:height
        if sx<=0 || sy<=0 {return}
        let h2=sy/2,w2=sx/2, light=LC.ramp, shadow=LC.dark
        for y in 0..<sy {
            let dy=h2-y
            let row=((2*y+1)*h/(2*sy))*w
            let shift=whole((slant-tilt)*Float(dy))
            for x in 0..<sx {
                let key=indices[row+(2*x+1)*w/(2*sx)]
                if key<0 {continue}
                let dx=face*(x-w2)+shift
                let v = pos.y+dy+whole(Float(dx)*tilt)
                g.dot(pos.x+dx,v,light[shade ? shadow[key]:key])
            }
        }
    }
}

// Each cluster is written top-to-bottom. A dot leaves the previous layer visible.
private enum InkTiles {
    static let crown = InkStamp([
        "........00.....",
        ".......0430....",
        ".....0045430...",
        "...0046634330..",
        "..04655432430..",
        ".0454432234320.",
        ".0543322443210.",
        "0443224432110..",
        "033214332110...",
        "0321232210.....",
        "02112210.......",
        ".11110........."
    ])
    static let crest = InkStamp([
        ".......00......",
        "......0430.....",
        ".....045430....",
        "...004664330...",
        "..04555432230..",
        ".0454432234320.",
        ".0543223543320.",
        "04321365432210.",
        "0321455432210..",
        "022343322100...",
        ".11222110......"
    ])
    static let flame = InkStamp([
        "..........00..",
        ".........040..",
        "........04530.",
        "......0046530.",
        "..00004665420.",
        ".054455543320.",
        "0443333332210.",
        "0332222222110.",
        "022111111210..",
        ".0111000110...",
        ".......000...."
    ])
    static let curl = InkStamp([
        "...000000......",
        ".0045555500....",
        "0345566554300..",
        "03343333454320.",
        "02223322344320.",
        ".1221443123420.",
        "..125554113320.",
        ".0344334302320.",
        ".0332133402320.",
        ".0221032103320.",
        "..021001123310.",
        "..012222233210.",
        "...0123332210..",
        "....01122110...",
        "......0000....."
    ])
    static let ringlet = InkStamp([
        "........0020...",
        "......0034430..",
        "....003455430..",
        "...03455432320.",
        "..045443223320.",
        ".0454322433210.",
        ".054321343210..",
        "0443211233210..",
        "033211012210...",
        "033222011100...",
        ".033221100.....",
        "..011100......."
    ])
    static let whorl = InkStamp([
        "....00000000.....",
        "..004455554400...",
        ".03455666554430..",
        ".044432233344430.",
        "04432000112234430",
        "03420445543013430",
        "03314554333202330",
        "03214530034301330",
        "03204540234301230",
        "03213453343201230",
        "03212344432012320",
        ".0321222211023320",
        ".0332100001233210",
        "..03332222333210.",
        "...0A33333321A0..",
        "....0BEDDCBBA0...",
        ".....00000000...."
    ])
    static let ear = InkStamp([
        "...........00",
        "..........0F0",
        ".........0ED0",
        "........0EDB0",
        ".......0EDBA0",
        "......0EDBrA0",
        "....00EDBrsA0",
        "...0EEDBrrrA0",
        "..0EDBrsmrrA0",
        ".0EDBrsmrrBA0",
        ".0DBrsmmrrB0.",
        "0DBrsmmrrBA0.",
        "0CArmmmrrA0..",
        "0BAmmmrrA0...",
        ".0BAmrrA0....",
        "..0CBAA0.....",
        "...0000......"
    ])
    static let earBack = InkStamp([
        "...........00",
        "..........040",
        ".........0540",
        "........05430",
        ".......045330",
        "......0443320",
        "....004343220",
        "...034C332220",
        "..0343C322110",
        ".0343B3222110",
        ".033B3221110.",
        "033A22211110.",
        "03312211110..",
        "0322221110...",
        ".02211110....",
        "..011110.....",
        "...0000......"
    ])
    static let earKnot = InkStamp([
        ".0000...",
        "045540..",
        "0532330.",
        "0220330.",
        ".013420.",
        "0A33210.",
        "0EC110..",
        ".CD00..."
    ])
    static let brow = InkStamp([
        "...............00",
        "...........00.0E0",
        "......00..0D00ED0",
        ".....0E0.0EDEECA0",
        "..0000D00EEDDCB0.",
        ".0EFEDDDEDDCCB0..",
        "0EDBAADCCBBBA0...",
        "0DB0DECAA0000....",
        "0CBADCBA0........",
        ".0BCBBA0.........",
        "..0AAA0..........",
        "...000..........."
    ])
    static let eye = InkStamp([
        "....0000000..",
        "..00111111100",
        ".00uuuuuuuu10",
        "00uttttttttu0",
        "00tjjjjjjjtu0",
        "00tjjjkkkjtu0",
        "00tjjkkllkju0",
        ".0utjkkklkj10",
        ".0Butjkkjt0B0",
        "..0CB0000BC0.",
        "...00CDDC00..",
        ".....0000...."
    ])
    static let pupil = InkStamp([
        ".00000.",
        "0000000",
        "0000000",
        "0000000",
        "0001000",
        "0111110",
        ".01uu0.",
        "..000.."
    ])
    static let shut = InkStamp([
        "..........00",
        "00......000.",
        ".00000000C0.",
        "..0BDDDCB0..",
        "...000000..."
    ])
    static let smile = InkStamp([
        "...00000....",
        "..0DEEED0...",
        ".000000000..",
        "00.......000",
        "0..........0"
    ])
    static let bridge = InkStamp([
        "....00000....",
        "...0455540...",
        "..044454430..",
        "..033443330..",
        ".03223332220.",
        "0322222222220"
    ])
    static let beard = InkStamp([
        "...0000000000000000000...",
        ".00222222222222222222200.",
        "0243322222222222222234420",
        "0344332222222222222334430",
        "0234433332222222233344320",
        ".03344333333333333344330.",
        ".02333443333333334433320.",
        "..022233444444444332220..",
        "...0112223333333222110...",
        "....00112223332221100....",
        "......0001122211000......",
        ".........0000000........."
    ])
    static let jaw = InkStamp([
        "....00000000000....",
        "..001111111111100..",
        ".01233333333333210.",
        "0123344444444433210",
        ".01233333333333210.",
        "..012222222222210..",
        "...0111111111110...",
        ".....000000000....."
    ])
    static let lip = InkStamp([
        "....00000...00000....",
        "..00345430003454300..",
        ".0345655432345555430.",
        ".0455444332334445430.",
        "0443D33333333333D4330",
        "0333333C32323C3333330",
        "0332C33221012233C2320",
        ".0222221100011222220.",
        "..0100000...0000010..",
        "...00...........00..."
    ])
    static let nose = InkStamp([
        ".0000000.",
        "045655430",
        "033333320",
        "010222010",
        ".0111110.",
        "..01010..",
        "...000..."
    ])
    static let browJewel = InkStamp([
        "...0...",
        "..0E0..",
        ".0EDD0.",
        "0EDkC0.",
        "0DCjuC0",
        ".0CjB0.",
        "..0B0..",
        "...0..."
    ])
    static let horn = InkStamp([
        "....00.....",
        "....0q0....",
        "...0qp0....",
        "...0qps0...",
        "...0psr0...",
        "..0qpssr0..",
        "..0qpssr0..",
        "..0psrrm0..",
        ".0EEDCBBA0.",
        ".0psrrsrm0.",
        ".0qpsssrm0.",
        ".0psssrrm0.",
        ".0srrrmm00.",
        "0FFEEDDCCB0",
        "0AqpsssrrA0",
        "0Aqpsssrrm0",
        "0Apsssrrrm0",
        "0AsrrrmmmA0",
        ".0EEEDDCB0.",
        "..0DCCBA0..",
        "...0BB00...",
        "....00....."
    ])
    static let flameTail = InkStamp([
        ".......00.........",
        ".......050........",
        ".......0540.......",
        "......045430......",
        "......0E45430.....",
        ".....04D345430.00.",
        "....045C2343300430",
        "....054BD223204530",
        "...04532CD33204320",
        "...034322BD3203320",
        "..0432CDC2C3203320",
        ".0432DEBDC32203210",
        ".0432DB3CC2323210.",
        ".0332CB332222130..",
        "03232BD334321330..",
        "032222CA54323430..",
        "0321123333214320..",
        ".03211222221120...",
        ".0122221111220....",
        "..01111111100.....",
        "....0000000......."
    ])
    static let flick = InkStamp([
        ".......00",
        "......040",
        ".....0450",
        "...004530",
        "..0344320",
        ".03433210",
        "04533210.",
        "0332210..",
        "022110...",
        ".0000...."
    ])
    static let shoulder = InkStamp([
        "......0B0...",
        ".....0CD0...",
        "....0EDB0...",
        "...0EDB0....",
        "..0EDB0.....",
        ".0EDB0......",
        "0DEB0BDC0...",
        "0DC00C0BC0..",
        "0DC00A0DC0..",
        ".0CD000D0...",
        "..0CCDDC0...",
        "...0BBB0....",
        "....0DB0....",
        ".....0C0....",
        "......0B0...",
        ".......0...."
    ])
    static let cuff = InkStamp([
        "....0000.....",
        "...0EDDC0....",
        "000EDuuDC000.",
        "0CBCujktBCBC0",
        "0DDCButBCCBA0",
        ".0rCCBBCArr0.",
        ".0EDDDDDCCC0.",
        "..000000000.."
    ])
    static let toes = InkStamp([
        ".....00000.....",
        "...00454430....",
        "..03433333400..",
        ".0443222114430.",
        "04320344303330.",
        "04320433203220.",
        "0EC20FDC20DC10.",
        "0DB10EC110CB10.",
        "0C000D0000B000.",
        "00..000..000..."
    ])
    static let heel = InkStamp([
        ".....0000....",
        "...00444300..",
        "..0443333430.",
        ".04332222330.",
        "0432233332320",
        "0332344443220",
        "0321122222110",
        "0211111111110",
        ".01111111110.",
        "..000000000.."
    ])
    static let pads = InkStamp([
        ".....00......",
        "..000E00000..",
        ".0E00D000E0..",
        ".0C440344C0..",
        "034334433430.",
        "03B22B22B230.",
        "02C12C22C120.",
        "021111111120.",
        "0211ABC11120.",
        "021ACCCB1120.",
        "012ABBBBA210.",
        ".012AAA2210..",
        "..01222210...",
        "...000000...."
    ])
    static let seal = InkStamp([
        "......000......",
        ".....0EDC0.....",
        ".00000D0B00000.",
        "0FEEDDDDDDDDCB0",
        "0ECAAAAAAAAACB0",
        "0EAEDDDDDDCACB0",
        "0EAEBBBBBBDACB0",
        "0EAEBBDkDBDACB0",
        "0DAEBCkjtBDABB0",
        "0DAEBBDtBBDABB0",
        "0CAEBBBBBBCABB0",
        "0CADDDDDDDCABA0",
        "0CBAAAAAAAAABA0",
        "0BCCBBBBBBBBBA0",
        ".000000B000000.",
        "......0D0......",
        "......0j0......",
        ".......0......."
    ])
}


// Joint-space anchors are projected in half units. The silhouettes and highlights
// below are authored in pixels rather than sampled from any 3-D surface.
private typealias Tile = InkTiles
private func displaced(_ p:Cell, _ x:Int, _ y:Int)->Cell { Cell(p.x+x,p.y+y) }
private func halfway(_ a:V,_ b:V,_ f:Float = 0.5)->Cell { at(a+(b-a)*f) }

private struct InkSprite {
    let g:PixelGrid
    let p:Pose
    let joint:[Mat]
    let muzzleAxis,bodyAxis:V
    let roll:Float
    init(_ grid:PixelGrid,_ pose:Pose,_ yaw:Float,_ altitude:Float) {
        self.g=grid; self.p=pose
        let view=S(V(repeating:0.5))*pivot(V(0,78,0),RX(altitude))*RY(yaw)
        let mounts=poseMoheng(pose).map {view*$0}
        joint=mounts
        muzzleAxis=mounts[1].direction(V(0,0,2))
        bodyAxis=mounts[0].direction(V(0,0,2))
        roll=clamp(-mounts[1].direction(V(0,2,0)).x,-0.42,0.42)
    }
    @inline(__always) func v(_ bone:Int,_ x:Float=0,_ y:Float=0,_ z:Float=0)->V {
        joint[bone].point(V(x,y,z))
    }
    @inline(__always) func xy(_ bone:Int,_ x:Float=0,_ y:Float=0,_ z:Float=0)->Cell {
        at(v(bone,x,y,z))
    }
    @inline(__always) func spot(_ c:Cell,_ rx:Int,_ ry:Int,_ color:Int) {
        g.oval(c.x,c.y,rx,ry,color)
    }
    func tube(_ a:V,_ b:V,_ r:Float,_ tip:Float,_ color:Int,_ dx:Int=0,_ dy:Int=0) {
        let count = max(1,whole(max(abs(b.x-a.x),abs(b.y-a.y))/max(1,min(3,tip))))
        for step in 0...count {
            let f=Float(step)/Float(count)
            let c=halfway(a,b,f), d=max(0,whole(lerp(r,tip,f)))
            g.oval(c.x+dx,c.y+dy,d,d,color)
        }
    }
    func soma() {
        let c=xy(0), x=c.x,y=c.y
        let rx = 15+whole(7.4*abs(bodyAxis.x))
        let ry = 12+whole(p.breath*0.49)
        g.oval(x,y,rx+1,ry+1,LC.edge)
        g.oval(x,y,rx,ry,LC.black)
        g.oval(x-1,y+2,rx-1,ry-2,LC.shadow)
        g.oval(x-1,y+5,rx-3,ry-5,LC.slate)
        g.oval(x-3,y+7,rx-7,ry-8,LC.blue)
        let side = bodyAxis.x<0 ? -1:1
        for i in 0...2 {
            let z=Float(i)*10-17
            Tile.crest.paint(g,xy(0,0,19,z),face:-side,width:10,height:7,shade:i==0)
        }
        // A single gilded flank motif stays visible in the run cycle.
        if abs(bodyAxis.x)>0.34 {
            let s:Float = -Float(side)
            let c=xy(0,29*s,-4,0)
            g.walk(c.x-5,c.y-1,[(2,0),(2,2),(2,0),(2,-2),(2,0)],LC.rust)
            g.walk(c.x-5,c.y,[(2,0),(2,2),(2,0),(2,-2),(2,0)],LC.copper)
            g.span(c.x-1,c.x+1,c.y+2,LC.gold)
        }
    }

    func cord() {
        let s=xy(18,0,-1.5,0)
        for sign:Float in [-1,1] {
            let a=xy(0,sign*25,13,32)
            for (dy,col) in [(-2,LC.edge),(-1,LC.amber),(0,LC.gold),(1,LC.lemon)] {
                g.line(a.x,a.y+dy,s.x,s.y+dy,col)
            }
        }
    }
    func talisman() {
        let c=xy(18,0,-16.5,0), axis=joint[18].direction(V(0,0,2))
        let width=6+whole(9*min(1,1.22*abs(axis.z))), height=8+whole(10*min(1,1.14*(1-abs(axis.y))))
        let tilt=joint[18].direction(V(2,0,0)).y
        Tile.seal.paint(g,c,width:width,height:height,tilt:tilt)
        if p.power>0.42 && width>10 {
            let f:Float=sin(8*p.time)*0.5+0.5
            g.line(c.x-2,c.y,c.x+2,c.y,LC.gold)
            g.line(c.x,c.y-2,c.x,c.y+2,LC.lemon)
            g.oval(c.x,c.y,1,1,f>0.5 ? LC.jade:LC.mint)
            g.dot(c.x,c.y,LC.white)
        }
        let b=xy(19,0,-3,0)
        if abs(b.y-c.y)<=height/2+2 && b.y<c.y-height/2+1 {
            g.line(c.x,c.y-height/2+2,b.x,b.y,LC.rust)
            spot(b,1,1,LC.edge); g.dot(b.x,b.y,LC.jade)
        }
    }

    func tail() {
        let start=v(14), bend=v(14,0,-5.4,-16), end=v(15)
        let sign:Int = end.x<start.x ? -1:1
        for (d,c) in [(Float(3.7),LC.edge),(2.9,LC.black),(2.0,LC.shadow)] {
            tube(start,bend,d,d-0.4,c)
            tube(bend,end,d-0.4,d-0.85,c)
        }
        let cuff=xy(14,0,0,-25.5)
        g.walk(cuff.x-3*sign,cuff.y-1,[(2*sign,-1),(2*sign,1),(2*sign,2)],LC.amber)
        g.walk(cuff.x-3*sign,cuff.y,[(2*sign,-1),(2*sign,1),(2*sign,2)],LC.gold)
        let plume=xy(15,0,17,-4)
        let twist=clamp(-joint[15].direction(V(0,2,0)).x,-0.65,0.65)
        Tile.flameTail.paint(g,plume,face:sign,tilt:twist)
        let tip=xy(sign<0 ? 16:17,Float(sign)*10,6,-9)
        Tile.flick.paint(g,displaced(tip,2*sign,0),face:sign,tilt:twist)
    }
    func limb(_ i:Int, _ far:Bool, _ handOnly:Bool=false) {
        let shoulder=v(24+i), elbow=v(28+i), paw=v(32+i)
        let s:Int=i%2==0 ? -1:1
        let profile=abs(bodyAxis.x)>0.42
        let side:Int=profile ? (bodyAxis.x<0 ? -1:1):s
        let point = i<2 ? clamp(s<0 ? p.left:p.right):0
        let pad = i<2 && max(point,p.hug*0.81)>0.47 && paw.z>0
        let cast = far ? LC.black:LC.shadow
        if !handOnly {
            tube(shoulder,elbow,7.6,6,LC.edge)
            tube(shoulder,elbow,6.5,5,cast)
            tube(shoulder,elbow,5,3,far ? LC.shadow:LC.slate,-1,1)
            if !far {
                let a=halfway(shoulder,elbow,0.19)
                spot(displaced(a,-2,1),3,3,LC.blue)
                if i<2 || profile {
                    let crest=halfway(shoulder,elbow,0.25)
                    let lean=clamp((shoulder.x-elbow.x)*(-0.031),-0.31,0.31)
                    Tile.shoulder.paint(g,displaced(crest,s,1),face:-side,
                                        width:i<2 ? 12:10,height:i<2 ? 16:14,tilt:lean)
                }
            }
        }
        tube(elbow,paw,5.1,4.24,LC.edge)
        tube(elbow,paw,4.4,3.22,cast)
        tube(elbow,paw,2.6,2.1,far ? LC.shadow:LC.slate,-1,0)
        let wrist=halfway(elbow,paw,0.37)
        let wristTilt = clamp((elbow.x-paw.x)*(-0.061),-0.44,0.44)
        Tile.cuff.paint(g,displaced(wrist,0,pad ? 0:1),face:s,width:12,height:7,
                        tilt:wristTilt,shade:far)
        if pad {
            let c=xy(32+i,0,0,4.6)
            let tilt=clamp(joint[32+i].direction(V(2,0,0)).y,-0.5,0.5)
            Tile.pads.paint(g,c,face:s,tilt:tilt)
        } else if bodyAxis.z < -0.36 {
            Tile.heel.paint(g,xy(32+i,0,0,1.5),face:s,shade:far)
        } else {
            let c=xy(32+i,0,0,6.2)
            Tile.toes.paint(g,c,face:-side,width:profile ? 15:13,shade:far)
        }
    }

    func render() {
        let bodyZ=v(0).z
        let legs=(0..<4).sorted { v(24+$0).z<v(24+$1).z }
        let reveal = -4.5*abs(bodyAxis.x)
        let tailBack=v(14).z<=bodyZ
        let headInFront = v(1).z>bodyZ-7
        if tailBack {tail()}
        if !headInFront {face()}
        for i in legs where v(24+i).z<bodyZ+reveal {limb(i,true)}
        soma()
        for i in legs where v(24+i).z>=bodyZ+reveal {limb(i,false)}
        if !tailBack {tail()}
        if bodyAxis.z > -0.24 {
            cord()
            talisman()
        }
        if headInFront {face()}
        for i in 0...1 where v(32+i).z>bodyZ+9 {
            let lift=i==0 ? p.left:p.right
            if lift>0.14 || p.hug>0.21 {limb(i,false,true)}
        }
    }
}


private extension InkSprite {
    func ear(_ i:Int,_ near:Bool,_ back:Bool) {
        let s:Int = i==0 ? -1:1
        let x=Float(s)
        var a=xy(2+i,42.3*x,29,4.1)
        if abs(roll)<0.003 && abs(muzzleAxis.x)<0.015 && abs(p.wiggle)<0.07 {
            // Two independent twitches must not quantize a level pair of ears into a tilt.
            let center=xy(1,42.3*x,29,4.1)
            if abs(a.y-center.y)<=1 {a.y=center.y}
        }
        let up=joint[2+i].direction(V(0,2,0))
        let angle=clamp(-up.x,-0.64,0.64)
        let width=near ? 13:max(5,whole(7+6*abs(muzzleAxis.z)))
        let tile=back ? Tile.earBack:Tile.ear
        let f = back ? -s:s
        tile.paint(g,a,face:f,width:width,tilt:angle,shade:!near && abs(muzzleAxis.x)>0.54)
        if !back && (near || abs(muzzleAxis.z)>0.8) {
            let knot=xy(2+i,36.5*x,17.4,14)
            Tile.earKnot.paint(g,knot,face:f,tilt:angle)
        }
    }
    func horn() {
        let base=v(1,0,27.4,18), tip=v(1,0,67.8,28.7)
        let span = max(6,whole(tip.y-base.y)+2)
        let slant = clamp((tip.x-base.x)/Float(span),-0.96,0.96)
        let center = halfway(base,tip)
        Tile.horn.paint(g,center,height:span,slant:slant)
    }
    func cheek(_ i:Int, _ near:Bool) {
        let s:Int=i==0 ? -1:1
        let x=Float(s)
        let q=xy(12+i,36*x,-10.2,18.9)
        let width=near ? 15:max(5,whole(15*abs(muzzleAxis.z)))
        Tile.ringlet.paint(g,xy(12+i,26.7*x,-22.3,20),face:s,width:width-1,height:12,tilt:roll)
        Tile.curl.paint(g,q,face:s,width:width,tilt:roll,shade:!near && abs(muzzleAxis.x)>0.45)
    }
    func eyes(_ i:Int) {
        let s:Int=i==0 ? -1:1
        let sign=Float(s)
        let normal = muzzleAxis.z-0.55*muzzleAxis.x*sign
        guard normal>0.065 else {return}
        let width = max(4,whole(min(1,0.075+normal*1.20)*14))
        let tall = 12-whole(abs(muzzleAxis.y))
        let c = xy(6+i,19.1*sign,-3.7,31.5)
        let shut = max(p.sleep,p.blink)
        let h = max(3,whole(Float(tall)*(1-0.80*shut)))
        if shut>0.76 {
            let stamp=p.smile>0.64 && p.sleep<0.2 ? Tile.smile:Tile.shut
            stamp.paint(g,c,face:s,width:width,tilt:roll)
        } else {
            Tile.eye.paint(g,c,face:s,width:width,height:h,tilt:roll)
            let center = xy(8+i,18.4*sign,-2.7,36.8)
            let k = whole(clamp(Float(center.x-c.x),-2,2))
            let dy = whole(clamp(Float(center.y-c.y),-1,1))
            let a = displaced(c,width<7 ? 0:k,dy)
            let pw=max(2,whole(Float(width)*0.445)), ph=max(2,h-5)
            Tile.pupil.paint(g,a,face:s,width:pw,height:ph,tilt:roll)
            if h>4 && width>5 {
                let white=displaced(a,pw>5 ? -1:0,ph>5 ? 1:0)
                g.dot(white.x,white.y,LC.white)
                if width>=11 && ph>5 {
                    g.dot(white.x,white.y-1,LC.white)
                    g.dot(white.x+1,white.y,LC.white)
                    g.dot(a.x+1,a.y-1,LC.mint)
                }
            }
        }
        if p.blush>0.31 && normal>0.46 {
            let cheek=xy(12+i,28.6*sign,-13.7,28.1)
            let n=p.blush>0.63 ? 2:1
            for j in 0..<n {
                let x=cheek.x+s*(1+3*j)
                g.line(x-1,cheek.y-1,x,cheek.y,LC.ramp[15])
                g.dot(x,cheek.y,p.blush>0.75 ? LC.ramp[17]:LC.rose)
            }
        }
        let brow=xy(10+i,22.4*sign,13.1,29.7)
        let angle = clamp(roll-0.13*sign*abs(p.smile),-0.43,0.43)
        Tile.brow.paint(g,brow,face:s,width:max(6,width+3),height:12,tilt:angle)
    }
    func snout() {
        let dx=muzzleAxis.x
        let sign=dx>0 ? -1:1
        let width=14+whole(7*max(0,muzzleAxis.z))
        // Give the muzzle a distinct silhouette in profile.
        let projection = 11.1*dx*dx
        let jaw=xy(4,0,-27.7,34.1+projection)
        let lip=xy(1,0,-20.5,38.2+projection)
        let tip=xy(1,0,-15.5,45.3+projection)
        let opening=whole(clamp(p.mouth)*4)
        let chin=xy(4,0,-34.4,19+projection)
        Tile.beard.paint(g,chin,width:width+4,height:10+whole(5*muzzleAxis.y),tilt:roll,shade:muzzleAxis.y<0.23)
        Tile.jaw.paint(g,jaw,width:width-2,height:7,tilt:roll)
        if opening>0 {
            let o=xy(5,0,-24.6,40.6+projection)
            spot(o,width/3,1+opening/2,LC.edge)
            if opening>1 {
                spot(displaced(o,0,-1),width/4-1,opening/3,LC.garnet)
                g.span(o.x-2,o.x+2,o.y-1,LC.rose)
                g.span(o.x-1,o.x+1,o.y,LC.ramp[17])
            }
        }
        Tile.lip.paint(g,lip,face:sign,width:width,tilt:roll)
        for side:Int in [-1,1] {
            if Float(side)*dx>0.69 {continue}
            let f=xy(side<0 ? 22:23,Float(side)*13,-24.77,40.3+projection)
            g.span(f.x-1,f.x,f.y,LC.ivory)
            g.dot(f.x,f.y-1,LC.gold)
            if p.smile>0.35 {
                g.dot(f.x+side,f.y+1,LC.edge)
                g.dot(f.x+2*side,f.y+2,LC.edge)
            }
        }
        Tile.nose.paint(g,tip,face:sign,width:width>18 ? 9:7,height:6,tilt:roll)
    }

    func face() {
        let c=xy(1), x=c.x,y=c.y, z=muzzleAxis.z
        let lateral=muzzleAxis.x
        let front=z > -0.17
        let near=lateral>0 ? 0:1, far=1-near
        let symmetric=abs(lateral)<0.31
        // The cone and far ear pass behind the silhouette in profile.
        if !front {horn()}
        ear(far,false,!front)
        if !symmetric {ear(near,true,z<0)}
        g.oval(x,y,23,21,LC.edge)
        g.oval(x-1,y,22,20,LC.black)
        g.oval(x-1,y+1,21,19,LC.shadow)
        for side:Int in [-1,1] {
            let s=Float(side)
            for k in 0..<3 {
                let u=Float(k)
                let dx=whole(s*(21.1-u*1.24) + roll*(u*6-3))
                let dy=whole(3.8-u*8+roll*19*s)
                Tile.flame.paint(g,displaced(c,dx,dy),face:side,width:k==1 ? 15:14-k,height:k==1 ? 13:12-k,
                                 tilt:roll,shade:k==2)
            }
            let q=displaced(c,side*12-whole(roll*15),15+whole(roll*Float(side*12)))
            Tile.crown.paint(g,q,face:side,tilt:roll)
        }
        let forelock=displaced(c,-whole(roll*17),17)
        Tile.crest.paint(g,displaced(forelock,-4,-1),face:-1,tilt:roll)
        Tile.crest.paint(g,displaced(forelock,4,1),tilt:roll)
        let panel=xy(1,0,1.8,6.6)
        spot(panel,18,16,LC.shadow)
        spot(displaced(panel,0,2),17,14,LC.slate)
        spot(displaced(panel,-1,7),13,8,LC.blue)
        spot(displaced(panel,-1,10),11,6,LC.slate)
        // A combed crown above the temple scrolls. Small stepped islands
        // continue the lock shapes through the forehead on an up/down nod.
        for sign:Int in [-1,1] {
            let d=Float(sign)
            let f=abs(z)
            let outer=xy(1,19*d,25.5,9)
            let inner=xy(1,8.5*d,30.2,10)
            Tile.crown.paint(g,outer,face:sign,width:14,height:13,tilt:roll)
            Tile.crest.paint(g,inner,face:sign,width:12,height:10,tilt:roll,shade:f<0.55)
        }
        if !front {
            if z > -0.43 {snout()}
            let q=xy(1,0,1,-18)
            for side:Int in [-1,1] {
                let d=Float(side)
                let k=displaced(c,side*9-whole(roll*7),6+whole(roll*d*9))
                Tile.curl.paint(g,k,face:side,width:15,height:16,tilt:roll,shade:true)
            }
            Tile.whorl.paint(g,q,width:11+whole(7*max(0,-z)),tilt:roll)
            for side:Int in [-1,1] {
                let f=Float(side)
                let pos=displaced(c,side*13,-6+whole(roll*f*13))
                Tile.ringlet.paint(g,pos,face:side,tilt:roll)
            }
            ear(near,true,true)
            if z<(-0.55) {ear(far,false,true)}
            return
        }
        if z>0.48 {cheek(far,symmetric)}
        if abs(lateral)>0.40 {
            let s:Float=near==0 ? -1:1
            let temple=xy(1,41*s,3.1,-3.3)
            Tile.crest.paint(g,temple,face:Int(s),width:13,height:13,tilt:roll,shade:true)
        }
        cheek(near,true)
        if z>0.65 || symmetric {ear(far,symmetric,false)}
        ear(near,true,false)
        let faceCenter=xy(1,0,0.1,33.1)
        Tile.bridge.paint(g,faceCenter,width:9,height:9,tilt:roll)
        if z<0.42 {horn()}
        eyes(far)
        eyes(near)
        let forehead=xy(1,0,15.9,33)
        if z>0.26 {Tile.browJewel.paint(g,forehead,width:max(4,whole(z*7)),height:7,tilt:roll)}
        if z>=0.42 {horn()}
        snout()
    }
}

func drawPixelInk(_ g:PixelGrid, _ p:Pose, yaw:Float, elevation:Float) {
    InkSprite(g,p,yaw,elevation).render()
    // Each lock already carries a dark keyline. Only repair newly exposed cut
    // edges and single-cell gaps caused by shearing articulated layers.
    var rim=[Int]()
    rim.reserveCapacity(64)
    let dark=UInt32(LC.edge)|0xff000000
    g.words.withUnsafeBufferPointer { buf in
        for y in 1..<127 {
            for x in 1..<127 {
                let k=y*128+x
                if buf[k] != 0 {continue}
                let l=buf[k-1],r=buf[k+1],b=buf[k+128],t=buf[k-128]
                if l|r|b|t == 0 {continue}
                if (l != 0 && l != dark) || (r != 0 && r != dark) ||
                   (b != 0 && b != dark) || (t != 0 && t != dark) || l&r&b&t != 0 {
                    rim.append(k)
                }
            }
        }
    }
    for i in rim {g.dot(i%128-64,111-i/128,LC.edge)}
    // A new rim can itself enclose a pinhole. Only inspect its immediate neighbors.
    for i in rim {
        for off in [-1,1,-128,128] {
            let k=i+off
            guard k>128 && k<16255 && g.words[k]==0 else {continue}
            if g.words[k-1] & g.words[k+1] & g.words[k-128] & g.words[k+128] != 0 {
                g.dot(k%128-64,111-k/128,LC.edge)
            }
        }
    }
}

#if MAKE_ICON
func inkPortrait(_ g:PixelGrid) {
    InkSprite(g,Pose(),0,0).face()
}
#endif
