import AppKit
import SwiftUI
import Metal
import QuartzCore
import simd

@MainActor
final class Director:ObservableObject {
    @Published private(set) var act=Act.touch
    @Published private(set) var points=0
    @Published private(set) var seconds=0
    @Published private(set) var finished=false
    @Published private(set) var note=""
    private var started=CACurrentMediaTime()
    private var hintUntil=0.0
    private var game=StarGame()
    private let players=Friend.allCases.map {Animator($0)}
    private var focus=Attention()
    private var snapshots=[MotionFrame]()
    private var latest=[(Friend,Pose,Stage)]()
    private var phase:Float=0
    var help:String {
        if !note.isEmpty {return note}
        switch act {
        case .touch:return "点头顶、脸和脚，双击跳起来"
        case .feed:return "点任意一只，送它爱吃的零食"
        case .rain:return finished ? "接住 \(points) 颗，再点一次「接星星」重玩":"点中或划过星星   \(points) / 12    ·    \(seconds) 秒"
        case .relay:return "桃桃云发球，跟着星星看"
        case .charm:return "桃花飞吻、星环解码、金印生辉"
        case .journey:return "花雨、星轨和祥云"
        case .ensemble:return "三只轮流领奏，最后一起谢幕"
        }
    }
    func begin(_ selection:Act,_ nest:Nest,at now:Double=CACurrentMediaTime()){
        if act.concert {nest.sound.stop()}
        act=selection;points=0;finished=false;seconds=Int(ceil(selection == .rain ? StarGame.end:0))
        lastPass = -1
        game=StarGame(seed:Int.random(in:0...136))
        note="";focus=Attention();snapshots.removeAll(keepingCapacity:true)
        started=now
        for a in players {a.trigger(.idle,now:now,instant:true)}
        switch selection {
        case .ensemble:nest.sound.ensemble()
        case .charm,.journey:nest.sound.play(.blue,.sparkle)
        case .relay:nest.sound.play(.peach,.toss)
        case .rain:nest.sound.play(.blue,.greet)
        default:break
        }
    }
    private var lastPass:Int = -1
    func touch(_ q:Point, _ count:Int,_ nest:Nest,at now:Double=CACurrentMediaTime()) {
        if act == .rain {
            if !finished,let id=game.hit(q,at:now-started) {
                points=game.caught.count
                players[id.rawValue].trigger(.jump,now:now)
                nest.sound.play(id,.sparkle)
            }
            return
        }
        guard count>0 else{return}
        if act.concert {begin(.touch,nest,at:now)}
        let id=Bay.lane(q),site=Bay.world(q,for:id)
        let pose=snapshots.count == 3 ? snapshots[id.rawValue].pose:Pose()
        let action:Move
        if act == .feed {action = .eat}
        else if count>=2 {action = .jump}
        else if site.y>185 || site.y < -5 || abs(site.x)>82 {action = .wave}
        else {action=TouchMap.response(site,id,pose)}
        nest.interacting(now)
        players[id.rawValue].trigger(action,now:now)
        if let c=nest.cue(action) {nest.sound.play(id,c)}
        note=id.name+" · "+action.title(id);hintUntil=now+1.9
    }
    func frame(_ now:Double,_ size:CGSize,_ cursor:Point?,_ nest:Nest)->LiveFrame {
        if act.concert || (act == .rain && !finished) {nest.interacting(now)}
        var time=max(0,now-started)
        phase=Float(now.truncatingRemainder(dividingBy:3600))
        if !note.isEmpty && now>=hintUntil {note=""}
        if act.concert && time>=act.length {begin(.touch,nest,at:now);time=0}
        var overlays=[Mark]()
        if act == .rain {
            let remaining=max(0,Int(ceil(StarGame.end-time)))
            if remaining != seconds {seconds=remaining}
            if !finished && (seconds==0 || points==StarGame.count) {
                finished=true
                for a in players {a.trigger(points==StarGame.count ? .celebrate:.clap,now:now)}
                nest.sound.play(.ink,.finish)
            }
            overlays=game.overlays(time)
        } else if act == .relay,let beat=RelayBeat(time),lastPass != beat.index {
            lastPass=beat.index
            if beat.index>0 {nest.sound.play(beat.source,.toss)}
        }
        var local:[MotionFrame]?
        if !act.concert {
            let aim=act == .rain ? game.available(time).first?.point:cursor
            let weight:Float
            if let aim {
                weight=act == .rain ? 1:(nest.follow ? focus.weight(aim,at:now):0)
            } else {weight=0}
            snapshots.removeAll(keepingCapacity:true)
            for a in players {
                let q=aim.map {Bay.world($0,for:a.id)-Point(0,105)} ?? .zero
                let gaze=q/max(72,simd_length(q))*weight*0.78
                snapshots.append(a.update(now,target:gaze))
            }
            local=snapshots
        }
        latest=Bay.team(size,style:nest.edition,act:act,time:time,clock:phase,live:local,overlays:overlays)
        return LiveFrame(actor:latest[0].0,pose:latest[0].1,stage:latest[0].2,
                         others:Array(latest.dropFirst()),gardenTime:phase)
    }
    func picture(_ nest:Nest) {
        guard !latest.isEmpty,let win=nest.studio?.window else{return}
        let engine=nest.engine,tex=nest.engine.texture(3072,1728)
        let shot=latest.map { id,p,s -> (Friend,Pose,Stage) in
            var stage=s
            let f=Bay.foot(id)*2
            stage.x=f.x;stage.y=f.y;stage.scale=Bay.scale*2
            return (id,p,stage)
        }
        let b=engine.render(target:Target(),to:tex,actors:shot,gardenTime:phase)
        b.commit();b.waitUntilCompleted()
        if b.error != nil {note="照片渲染失败";hintUntil=CACurrentMediaTime()+3;return}
        let panel=NSSavePanel()
        panel.nameFieldStringValue="三小只-"+nest.edition.short+"-星屿湾.png"
        panel.allowedContentTypes=[.png]
        panel.beginSheetModal(for:win) {[weak self] result in
            guard result == .OK,let url=panel.url,let self else{return}
            do {try writePNG(imageFromTexture(tex),url.path);self.note="合照已保存"}
            catch {self.note="保存失败，请检查文件夹权限"}
            self.hintUntil=CACurrentMediaTime()+3
        }
    }
}

@MainActor
private struct BayCanvas:NSViewRepresentable {
    let nest:Nest
    let program:Director
    func makeNSView(context:Context)->LiveView {
        let v=LiveView(engine:nest.engine,frame:NSRect(x:0,y:0,width:768,height:432))
        v.setAccessibilityLabel("星屿湾。点三只宠物和它们玩，接星星时可以按住划过。")
        func point(_ pos:CGPoint,_ view:LiveView)->Point {
            let p=view.convert(pos,from:nil),s=view.bounds.size
            return Point(Float(p.x/max(1,s.width))*Bay.width,Float(1-p.y/max(1,s.height))*Bay.height)
        }
        v.onFrame={ [weak v,weak nest,weak program] now,size,dpi in
            guard let n=nest,let v,let program else{return nil}
            var cursor:Point?
            if let loc=v.window?.mouseLocationOutsideOfEventStream,v.bounds.contains(v.convert(loc,from:nil)) {
                cursor=point(loc,v)
            }
            return program.frame(now,size,cursor,n)
        }
        v.onRate={ [weak nest] f,hz in
            if nest?.fps != f {nest?.fps=f}
            if nest?.refresh != hz {nest?.refresh=hz}
        }
        v.onPress={ [weak v,weak nest,weak program] e in
            if let v,let n=nest {program?.touch(point(e.locationInWindow,v),e.clickCount,n)}
        }
        v.onMove={ [weak v,weak nest,weak program] e in
            if let v,let n=nest {program?.touch(point(e.locationInWindow,v),0,n)}
        }
        return v
    }
    func updateNSView(_ nsView:LiveView,context:Context){}
    static func dismantleNSView(_ v:LiveView,coordinator:()){v.detach()}
}

@MainActor
struct Theater:View {
    @ObservedObject var nest:Nest
    @ObservedObject var program:Director
    var body:some View {
        VStack(spacing:13) {
            HStack(spacing:12){
                Button {nest.closeBay()} label:{
                    HStack(spacing:5){
                        Image(systemName:"chevron.left")
                        Text("小屋")
                    }.foregroundStyle(Color.violet).padding(.vertical,7).padding(.horizontal,11)
                     .background(.white,in:Capsule())
                }.padding(.leading,60).keyboardShortcut(.cancelAction)
                Text("星屿湾").font(.system(size:18,weight:.bold))
                Spacer()
                Text(program.help).font(.system(size:12,weight:.medium)).foregroundStyle(Color.quiet)
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.82)
                Spacer()
                PresentationButton(nest:nest)
                Button {nest.edition = nest.edition == .pixel ? .toy:.pixel} label:{
                    Label(nest.edition.short,systemImage:nest.edition == .pixel ? "square.grid.3x3.fill":"cube")
                        .font(.system(size:13,weight:.semibold))
                }.help("切换画风")
                Button {nest.soundOn.toggle();if nest.soundOn {nest.sound.play(.blue,.greet)}}label:{
                    Image(systemName:nest.soundOn ? "speaker.wave.2.fill":"speaker.slash.fill").frame(width:26,height:30)
                }.accessibilityLabel(nest.soundOn ? "静音":"开启音效").help("互动音效")
                Button {program.picture(nest)}label:{Image(systemName:"camera.fill").frame(width:26,height:30)}
                    .accessibilityLabel("保存合照").help("保存带风景的合照")
            }.font(.system(size:14,weight:.semibold)).frame(height:42)
            BayCanvas(nest:nest,program:program).frame(width:768,height:432)
                .clipShape(RoundedRectangle(cornerRadius:19))
            HStack(spacing:8) {
                ForEach(Act.allCases,id:\.self){ mode in
                    Button {program.begin(mode,nest)}label:{
                        HStack(spacing:6){
                            Image(systemName:mode.symbol)
                            Text(mode.title)
                        }.font(.system(size:13,weight:.semibold)).frame(maxWidth:.infinity)
                         .frame(height:43).foregroundStyle(program.act==mode ? Color.white:Color.ink)
                         .background(program.act==mode ? Color.violet:Color.white,in:RoundedRectangle(cornerRadius:12))
                    }
                }
            }
        }.frame(width:768,height:564)
    }
}
