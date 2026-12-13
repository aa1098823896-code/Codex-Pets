import AppKit
import SwiftUI
import simd
private typealias ViewValue<Value> = SwiftUI.State<Value>
import QuartzCore

extension Color {
    init(hex:Int) {
        self.init(.sRGB,red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
    }
    static let ink=Color(hex:0x262536)
    static let quiet=Color(hex:0x696879)
    static let base=Color(hex:0xf8f8fb)
    static let violet=Color(hex:0x6554cb)
}
private extension Friend {
    var sky:[Int] {
        switch self {
        case .peach:return [0xffdedf,0xffeade,0xfff3e5,0xca5b79,0xf9c1bf]
        case .blue:return [0xcbdafa,0xdcecfc,0xf1f8ff,0x4362c3,0xb4c9f7]
        case .ink:return [0xc3e4da,0xdeeee2,0xfff2d3,0x267469,0xa8d4c4]
        }
    }
}
private extension Move {
    var symbol:String {
        switch self {
        case .idle:return "wind"
        case .left:return "figure.run"
        case .right:return "figure.run"
        case .wave:return "hand.wave.fill"
        case .jump:return "arrow.up.to.line"
        case .fail:return "cloud.rain.fill"
        case .wait:return "hourglass"
        case .work:return "keyboard.fill"
        case .review:return "magnifyingglass"
        case .pat:return "hand.raised.fill"
        case .tickle:return "face.smiling"
        case .shy:return "heart.square.fill"
        case .snuggle:return "heart.fill"
        case .eat:return "fork.knife"
        case .bow:return "person.fill"
        case .agree:return "checkmark.seal.fill"
        case .decline:return "xmark.seal.fill"
        case .peek:return "eye.fill"
        case .sleep:return "moon.zzz.fill"
        case .yawn:return "zzz"
        case .stretch:return "figure.cooldown"
        case .sneeze:return "cloud.bolt.fill"
        case .sit:return "chair.fill"
        case .listen:return "ear"
        case .bounce:return "arrow.up.and.down"
        case .twirl:return "arrow.triangle.2.circlepath"
        case .flip:return "arrow.uturn.up"
        case .float:return "cloud.fill"
        case .dance:return "music.note"
        case .clap:return "hands.clap.fill"
        case .juggle:return "circle.hexagongrid.fill"
        case .celebrate:return "party.popper.fill"
        case .charm:return "sparkles"
        case .flourish:return "wand.and.stars"
        case .ensemble:return "music.note.list"
        case .round:return "safari.fill"
        default:return "star.fill"
        }
    }
    var tint:Color {
        switch self {
        case .charm,.shy,.snuggle,.agree,.wave,.stretch,.dance,.wait,.listen:return Color(hex:0xd45678)
        case .pat,.bounce,.eat,.juggle,.sit,.clap,.celebrate,.work,.sneeze:return Color(hex:0xc17b2c)
        case .flip,.peek,.float,.bow,.yawn,.jump,.review,.left:return Color(hex:0x29887e)
        default:return Color.violet
        }
    }
}

@MainActor
final class StudioController:NSWindowController,NSWindowDelegate {
    private weak var nest:Nest?
    init(_ nest:Nest) {
        self.nest=nest
        let rect=NSRect(x:0,y:0,width:820,height:592)
        let w=NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],
                      backing:.buffered,defer:false)
        w.title="三小只";w.titleVisibility = .hidden;w.titlebarAppearsTransparent=true
        w.isReleasedWhenClosed=false;w.isMovableByWindowBackground=true
        w.backgroundColor=NSColor(calibratedRed:0.973,green:0.973,blue:0.985,alpha:1)
        w.contentView=NSHostingView(rootView:Studio(nest:nest).ignoresSafeArea())
        w.setContentSize(rect.size);w.center()
        super.init(window:w)
        w.delegate=self
        shouldCascadeWindows=false
    }
    func windowWillClose(_ notification:Notification) {nest?.studioClosed()}
    required init?(coder:NSCoder){fatalError()}
}

private struct TinySky:View {
    let id:Friend
    let pixel:Bool
    var body:some View {
        let colors=id.sky
        ZStack {
            LinearGradient(colors:colors.prefix(3).map{Color(hex:$0)},startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas {ctx,size in
                let w=size.width,h=size.height
                func box(_ x:CGFloat,_ y:CGFloat,_ rw:CGFloat,_ rh:CGFloat,_ ink:Color) {
                    let shape=Path(CGRect(x:x,y:y,width:rw,height:rh))
                    ctx.fill(shape,with:.color(ink))
                }
                func puff(_ x:CGFloat,_ y:CGFloat,_ f:CGFloat,_ tone:Color){
                    if pixel {
                        for (a,b,c) in [(0,0,84),(7,-6,68),(17,-12,37),(23,-18,24),(29,-24,12)] {
                            box(x+CGFloat(a)*f,y+CGFloat(b)*f,CGFloat(c)*f,6*f,tone)
                        }
                    } else {
                        let path=Path {p in
                            p.move(to:CGPoint(x:x,y:y))
                            p.addCurve(to:CGPoint(x:x+30*f,y:y-12*f),control1:CGPoint(x:x,y:y-9*f),control2:CGPoint(x:x+12*f,y:y-18*f))
                            p.addCurve(to:CGPoint(x:x+65*f,y:y-9*f),control1:CGPoint(x:x+32*f,y:y-32*f),control2:CGPoint(x:x+61*f,y:y-34*f))
                            p.addQuadCurve(to:CGPoint(x:x+84*f,y:y),control:CGPoint(x:x+80*f,y:y-12*f))
                        }
                        ctx.fill(path,with:.color(tone))
                    }
                }
                puff(-18,h*0.36,1.18,.white.opacity(0.46));puff(w-77,h*0.27,1.19,.white.opacity(0.54))
                puff(w-56,h*0.61,0.94,.white.opacity(0.53));puff(-24,h*0.75,1.28,.white.opacity(0.46))
                let points:[(CGFloat,CGFloat,CGFloat)]=[(0.19,0.19,3),(0.81,0.45,3),(0.11,0.56,2),(0.73,0.15,2),(0.2,0.66,3),(0.90,0.69,2),(0.52,0.086,2),(0.33,0.145,1.5)]
                for (i,s) in points.enumerated(){
                    let x=s.0*w,y=s.1*h,q=s.2
                    let color=i%3==0 ? Color(hex:colors[3]).opacity(0.43):.white.opacity(0.92)
                    box(x-2*q,y,5*q,q,color);box(x,y-2*q,q,5*q,color)
                    if q>=3 {box(x-q,y-q,q*3,q*3,color)}
                }
                if pixel {
                    let tone=Color(hex:colors[4]).opacity(0.36)
                    for i in -2...2 {
                        let l=CGFloat(91-abs(i*i)*14)
                        box(w*0.5-l,h-73+CGFloat(i*3),2*l,3,tone)
                    }
                }
            }
        }
    }
}
@MainActor
private struct StudioSurface:NSViewRepresentable {
    @ObservedObject var nest:Nest
    final class Drag {
        var start=Point.zero
        var offset=Point.zero
        var moved=false
        var attention=Attention()
        var pose=Pose()
        var startTime:Double=0
    }
    func makeNSView(context:Context)->LiveView {
        let v=LiveView(engine:nest.engine,frame:NSRect(x:0,y:0,width:320,height:362))
        let drag=Drag()
        v.onFrame={ [weak nest,weak v] now,size,dpi in
            guard let n=nest else{return nil}
            // Desktop display links are paused during window-only playback.
            if n.studioOnlyGroup {n.tickGroup(now)}
            if n.inGroup {return n.groupFrame(now,size,dpi)}
            let id=n.selected
            let s=Float(min(size.width/246,(size.height-70*dpi)/236))
            var gaze=Point.zero
            if let view=v,let window=view.window,n.follow,!drag.moved,n.orbit == .zero {
                let loc=view.convert(window.mouseLocationOutsideOfEventStream,from:nil)
                let w=drag.attention.weight(loc.float2,at:now)
                if view.bounds.contains(loc),loc.y>56 {
                    let q=(loc.float2-Point(Float(view.bounds.midX),70))*Float(dpi)/s-Point(0,106)
                    gaze=q/max(54,simd_length(q))*w*0.78
                }
            }
            let f=n.preview[id.rawValue].update(now,target:gaze)
            drag.pose=f.pose
            if n.current != f.move {n.current=f.move}
            let stage=Stage(x:Float(size.width*0.5),y:Float(size.height)-Float(70*dpi),
                            scale:s,yaw:n.orbit.x,elevation:n.orbit.y,shadow:true,marks:f.marks,edition:n.edition)
            return LiveFrame(actor:id,pose:f.pose,stage:stage)
        }
        v.onRate={ [weak nest] fps,hz in
            if nest?.fps != fps {nest?.fps=fps}
            if nest?.refresh != hz {nest?.refresh=hz}
        }
        v.onPress={ [weak nest] e in
            drag.start=e.locationInWindow.float2;drag.startTime=e.timestamp
            drag.offset=nest?.orbit ?? .zero;drag.moved=false
        }
        v.onMove={ [weak nest] e in
            guard nest?.inGroup == false else{return}
            let d=e.locationInWindow.float2-drag.start
            if simd_length_squared(d)<9 && !drag.moved {return}
            drag.moved=true
            nest?.orbit=Point(drag.offset.x+d.x*0.016,clamp(drag.offset.y-d.y*0.007,-0.37,0.38))
        }
        v.onRelease={ [weak nest,weak v] e in
            defer {drag.moved=false}
            guard let n=nest,!drag.moved,let view=v,!n.inGroup else{return}
            let q=view.convert(e.locationInWindow,from:nil).float2
            let s=Float(min(view.bounds.width/246,(view.bounds.height-70)/236))
            let world=(q-Point(Float(view.bounds.midX),70))/s
            let move:Move=e.clickCount==2 ? .jump:(e.timestamp-drag.startTime>0.53 ? .snuggle:TouchMap.response(world,n.selected,drag.pose))
            n.play(move,for:n.selected)
        }
        v.onScroll={ [weak nest] e in nest?.orbit.x+=Float(e.scrollingDeltaY)*0.029 }
        v.onMenu={ [weak nest] _ in nest?.orbit = .zero }
        return v
    }
    func updateNSView(_ nsView:LiveView,context:Context){}
    static func dismantleNSView(_ v:LiveView,coordinator:()) {v.detach()}
}
private struct TouchStyle:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.956:1)
            .opacity(configuration.isPressed ? 0.76:1)
            .animation(.easeOut(duration:0.10),value:configuration.isPressed)
            .contentShape(Rectangle())
    }
}
private struct ActionTile:View {
    let id:Friend
    let move:Move
    let active:Bool
    let action:()->Void
    @ViewValue private var hover=false
    var body:some View {
        Button(action:action) {
            VStack(spacing:8) {
                Image(systemName:move.symbol)
                    .font(.system(size:19,weight:.semibold))
                    .foregroundStyle(active ? Color.violet:move.tint)
                    .scaleEffect(x:move == .left ? -1:1,y:1)
                    .frame(width:30,height:24)
                Text(move.title(id)).font(.system(size:13,weight:.medium)).foregroundStyle(Color.ink)
            }.frame(maxWidth:.infinity).frame(height:77)
              .background(active ? Color(hex:0xedeaff):hover ? Color(hex:0xf2f1f9):.white,in:RoundedRectangle(cornerRadius:15))
              .overlay(RoundedRectangle(cornerRadius:15).stroke(active ? Color.violet.opacity(0.65):Color.black.opacity(0.048),lineWidth:active ? 1.4:1))
        }.buttonStyle(TouchStyle()).onHover{hover=$0}
    }
}
private struct Manual:View {
    var body:some View{
        VStack(alignment:.leading,spacing:15) {
            Text("和它们玩").font(.system(size:19,weight:.bold))
            let rows=[
                ("hand.tap","轻点头顶、脸颊、肚皮或小脚","每个部位都有不同的反应。双击会起跳。"),
                ("hand.point.up.left","来回摸头，或按住不放","轻轻扫过头顶几次，长按可以抱一抱。"),
                ("arrow.up.and.down.and.arrow.left.and.right","拖动摆放，快速松手抛起","靠近另一只松手，它们会互相打招呼。"),
                ("arrow.triangle.2.circlepath","拖动左侧预览，转动观察","桌面上按住 ⌥ 拖动或滚动。捏合调整大小。"),
                ("macwindow","演示模式","只在窗口播放，结束或关窗后恢复桌宠。"),
                ("pawprint.fill","右键宠物，或点菜单栏爪印","关闭小屋后仍可互动。鼠标穿透可从爪印关闭。")]
            ForEach(rows.indices,id:\.self) { i in
                HStack(alignment:.top,spacing:12){
                    Image(systemName:rows[i].0).frame(width:21).foregroundStyle(Color.violet)
                    VStack(alignment:.leading,spacing:3){
                        Text(rows[i].1).font(.system(size:13,weight:.semibold))
                        Text(rows[i].2).font(.system(size:12)).foregroundStyle(Color.quiet)
                    }
                }
            }
        }.padding(22).frame(width:360,alignment:.leading).foregroundStyle(Color.ink).preferredColorScheme(.light)
    }
}

struct PresentationButton:View {
    @ObservedObject var nest:Nest
    var body:some View {
        Button {nest.presentInStudio(!nest.presenting)} label:{
            HStack(spacing:5) {
                Image(systemName:nest.presenting ? "stop.circle.fill":"macwindow")
                Text(nest.presenting ? "结束演示":"演示模式")
            }.font(.system(size:12.5,weight:.semibold))
             .foregroundStyle(nest.presenting ? Color.white:Color.violet)
             .padding(.vertical,7).padding(.horizontal,10)
             .background(nest.presenting ? Color.violet:Color(hex:0xebe8fc),in:Capsule())
        }.help(nest.presenting ? "恢复桌宠和原来的位置":"暂时收起桌宠，只在窗口内演示动作和合演")
         .fixedSize()
    }
}

private struct Studio:View {
    @ObservedObject var nest:Nest
    @ViewValue private var showHelp=false
    @ViewValue private var settings=false
    private var id:Friend {nest.selected}
    private var hero:some View {
        ZStack {
            TinySky(id:id,pixel:nest.edition == .pixel && !nest.inGroup)
            StudioSurface(nest:nest)
            VStack(spacing:0){
                HStack(spacing:6){
                    Circle().fill(nest.fps>0 ? Color(hex:0x309469):Color.gray).frame(width:6,height:6)
                    Text(nest.fps>0 ? "\(nest.fps) 帧/秒":"同步中")
                        .font(.system(size:11,weight:.medium,design:.rounded)).monospacedDigit()
                }.padding(.horizontal,10).padding(.vertical,6)
                 .background(.white.opacity(0.76),in:Capsule())
                 .frame(maxWidth:.infinity,alignment:.leading)
                 .overlay(alignment:.trailing) {
                     if !nest.inGroup {
                         Button {
                             nest.loopPreview.toggle()
                             let current=nest.current
                             if current != .idle {nest.preview[id.rawValue].trigger(current,now:CACurrentMediaTime(),loop:nest.loopPreview)}
                             nest.alert(nest.loopPreview ? "预览循环播放":"预览播放一次")
                         } label: {
                             Image(systemName:"repeat").font(.system(size:13,weight:.semibold))
                             .foregroundStyle(nest.loopPreview ? .white:Color.ink)
                             .frame(width:31,height:31)
                             .background(nest.loopPreview ? Color.violet:Color.white.opacity(0.76),in:Circle())
                         }.accessibilityLabel("循环预览").help("循环播放小屋里的动作")
                     }
                 }
                Spacer()
                HStack(spacing:9){
                    Button{nest.orbit = .zero;nest.play(.idle,for:id)}label:{Image(systemName:"arrow.counterclockwise").frame(width:35,height:35).background(.white.opacity(0.80),in:Circle())}
                        .accessibilityLabel("回到正面站姿").help("回到正面站姿")
                    Spacer()
                    Text(nest.message.isEmpty ? (nest.inGroup ? nest.groupTitle:nest.current.title(id)):nest.message)
                        .font(.system(size:13,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(Color(hex:id.sky[3]))
                    Spacer()
                    Button{nest.savePhoto()}label:{Image(systemName:"camera.fill").frame(width:35,height:35).background(.white.opacity(0.80),in:Circle())}
                        .accessibilityLabel("保存透明照片").help("保存当前姿势的透明照片")
                }.font(.system(size:14,weight:.semibold)).foregroundStyle(Color.ink)
            }.padding(15)
        }.clipShape(RoundedRectangle(cornerRadius:23,style:.continuous))
         .frame(height:365)
    }
    var choices:some View {
        HStack(spacing:9){
            ForEach(Friend.allCases,id:\.self){actor in
                Button {
                    nest.endGroup()
                    nest.selected=actor
                    nest.orbit = .zero
                    nest.preview[actor.rawValue].trigger(.idle,now:CACurrentMediaTime(),instant:true)
                } label:{
                    VStack(spacing:4){
                        Image(nsImage:nest.thumbnail(actor)).resizable().interpolation(nest.edition == .pixel ? .none:.high).scaledToFit().frame(width:53,height:53)
                        Text(actor.name).font(.system(size:13,weight:actor==id ? .semibold:.medium))
                    }.frame(maxWidth:.infinity).frame(height:90)
                      .background(id==actor ? Color(hex:actor.sky[0]).opacity(0.39):.white,in:RoundedRectangle(cornerRadius:16))
                      .overlay(RoundedRectangle(cornerRadius:16).stroke(id==actor ? Color(hex:actor.sky[3]).opacity(0.74):Color.black.opacity(0.052),lineWidth:id==actor ? 1.4:1))
                }
            }
        }
    }
    private var header:some View {
        HStack(spacing:12) {
            HStack(spacing:7){
                Image(systemName:"pawprint.fill").foregroundStyle(Color.violet)
                Text("三小只").font(.system(size:18,weight:.bold))
            }.font(.system(size:18)).padding(.leading,64)
            Button {nest.openBay()}label:{
                HStack(spacing:5){
                    Image(systemName:"play.rectangle.fill")
                    Text("小剧场")
                }.font(.system(size:12.5,weight:.semibold)).foregroundStyle(Color.violet)
                    .padding(.vertical,7).padding(.horizontal,10)
                    .background(Color(hex:0xebe8fc),in:Capsule())
            }.help("到星屿湾一起玩")
            Spacer()
            HStack(spacing:0) {
                ForEach(Edition.allCases,id:\.self){skin in
                    Button{nest.edition=skin}label:{
                        HStack(spacing:6){
                            Image(systemName:skin == .pixel ? "square.grid.3x3.fill":"cube.fill").font(.system(size:11))
                            Text(skin.name).font(.system(size:13,weight:.semibold))
                        }.frame(width:103,height:29)
                         .background(nest.edition==skin ? Color.white:.clear,in:RoundedRectangle(cornerRadius:9))
                         .foregroundStyle(nest.edition==skin ? Color.ink:Color.quiet)
                    }
                }
            }.padding(3).background(Color(hex:0xeae9f0),in:RoundedRectangle(cornerRadius:11))
            Spacer()
            PresentationButton(nest:nest)
            Button{nest.soundOn.toggle();if nest.soundOn {nest.sound.play(id,.greet)}}label:{
                Image(systemName:nest.soundOn ? "speaker.wave.2.fill":"speaker.slash.fill").frame(width:29,height:30)
            }.accessibilityLabel(nest.soundOn ? "静音":"开启音效").help(nest.soundOn ? "静音":"开启合奏与互动音效")
            Button{showHelp.toggle()}label:{Image(systemName:"questionmark.circle").frame(width:25,height:30)}.accessibilityLabel("玩法").help("玩法").popover(isPresented:$showHelp,arrowEdge:.bottom){Manual()}
            Button{settings.toggle()}label:{Image(systemName:"slider.horizontal.3").frame(width:25,height:30)}.accessibilityLabel("偏好设置").help("偏好设置")
                .popover(isPresented:$settings,arrowEdge:.bottom){preferences}
        }.font(.system(size:16,weight:.medium)).frame(height:44)
    }
    private var preferences:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("桌面偏好").font(.headline)
            Toggle("看向附近的鼠标",isOn:$nest.follow)
            Toggle("偶尔自己活动",isOn:$nest.auto)
            Toggle("在桌面自由散步",isOn:$nest.wander)
            Toggle("互动音效",isOn:$nest.soundOn)
            Toggle("鼠标穿透",isOn:$nest.passThrough)
            Divider()
            Text(nest.presenting ? "演示结束后显示":"显示在桌面上").font(.headline)
            ForEach(Friend.allCases,id:\.self){f in
                Toggle(f.name,isOn:Binding(get:{nest.shown.contains(f)},set:{_ in nest.toggle(f)}))
            }
            Divider()
            Button("退出三小只"){ NSApp.terminate(nil) }.foregroundStyle(Color.violet)
        }.toggleStyle(.switch).controlSize(.small).font(.system(size:13)).padding(20).frame(width:242).preferredColorScheme(.light)
    }
    private var actionSide:some View {
        VStack(alignment:.leading,spacing:14){
            HStack(spacing:8){
                Text(id.name).font(.system(size:24,weight:.bold))
                Spacer()
                if nest.presenting {
                    Label("仅在窗口播放",systemImage:"macwindow").foregroundStyle(Color.violet)
                        .font(.system(size:12,weight:.medium))
                } else {
                    desktopToggle
                }
            }.frame(height:34)
            actionControls
        }.frame(height:468)
    }
    private var desktopToggle:some View {
        Button{nest.toggle(id)}label:{
            HStack(spacing:5){
                Image(systemName:nest.shown.contains(id) ? "checkmark.circle.fill":"plus.circle")
                Text(nest.shown.contains(id) ? "桌面已显示":"放到桌面")
            }.font(.system(size:12,weight:.medium))
             .foregroundStyle(nest.shown.contains(id) ? Color(hex:0x277860):Color.violet)
             .padding(.vertical,7).padding(.horizontal,11)
             .background(nest.shown.contains(id) ? Color(hex:0xe0f1e9):Color(hex:0xebe8ff),in:Capsule())
        }.help("切换这只宠物在桌面上的显示状态")
    }
    @ViewBuilder private var actionControls:some View {
        HStack(spacing:22){
            ForEach(Move.categories.indices,id:\.self){index in
                Button{nest.album=index}label:{
                    VStack(spacing:7){
                        Text(Move.categories[index].0).font(.system(size:14,weight:.semibold))
                            .foregroundStyle(nest.album==index ? Color.ink:Color.quiet)
                        Capsule().fill(nest.album==index ? Color.violet:.clear).frame(width:18,height:3)
                    }.frame(width:40,height:31)
                }
            }
            Spacer()
            Text("\(Move.categories[nest.album].1.count) 个动作").foregroundStyle(Color.quiet).font(.system(size:11.5))
        }
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:10){
            ForEach(Move.categories[nest.album].1,id:\.self){m in
                ActionTile(id:id,move:m,active:nest.current==m){nest.play(m,for:id)}
            }
        }.frame(height:251,alignment:.top)
        Spacer(minLength:0)
        HStack{
            Text("一起玩").font(.system(size:16,weight:.semibold))
            Spacer()
            if nest.inGroup {Button("停止"){nest.endGroup()}.foregroundStyle(Color.violet)}
        }.frame(height:20)
        HStack(spacing:10){
            groupButton("星星接力","star.fill",0xbc691d,0xffedcf){nest.group(relay:true)}
            groupButton("一起合奏","music.note.list",0x6247bc,0xe9e4ff){nest.group(relay:false)}
            groupButton("排排站","person.3.fill",0x267365,0xdaf2e9){nest.lineUp()}
        }
    }
    private func groupButton(_ title:String,_ symbol:String,_ tint:Int,_ color:Int,_ run:@escaping ()->Void)->some View {
        Button(action:run) {
            HStack(spacing:6) {
                Image(systemName:symbol);Text(title)
            }.font(.system(size:13,weight:.semibold))
                .foregroundStyle(Color(hex:tint)).frame(maxWidth:.infinity).frame(height:46)
                .background(Color(hex:color),in:RoundedRectangle(cornerRadius:14))
        }
    }
    private var cabin:some View {
        VStack(spacing:13) {
            header
            HStack(alignment:.top,spacing:26) {
                VStack(spacing:13) {hero;choices}.frame(width:338)
                actionSide
            }
            HStack(spacing:7){
                Image(systemName:"hand.draw").foregroundStyle(Color.quiet)
                Text("拖动预览转身，轻点宠物互动").foregroundStyle(Color.quiet)
                Spacer()
                if nest.presenting {
                    Text("结束演示或关闭小屋，桌宠会回到原位").foregroundStyle(Color.quiet)
                } else {
                    Text("桌面大小").foregroundStyle(Color.quiet)
                    Slider(value:Binding(get:{nest.size},set:{nest.resize($0)}),in:0.50...1.65).frame(width:130).controlSize(.small)
                    Text("\(Int((nest.size*100).rounded()))%").monospacedDigit().frame(width:39,alignment:.trailing)
                }
            }.font(.system(size:12)).frame(height:26)
        }.frame(width:772,height:564)
    }
    var body:some View {
        Group {
            if nest.bay {Theater(nest:nest,program:nest.director)}
            else {cabin}
        }.frame(width:820,height:592)
            .background(Color.base).foregroundStyle(Color.ink).tint(Color.violet)
            .buttonStyle(TouchStyle()).preferredColorScheme(.light)
    }
}
