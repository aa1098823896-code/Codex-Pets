import AppKit
import Combine
import Metal
import simd
import QuartzCore

@MainActor
final class MenuButton:NSMenuItem {
    private let perform:()->Void
    init(_ title:String,mark:Bool?=nil,key:String="",_ run:@escaping ()->Void) {
        perform=run
        super.init(title:title,action:#selector(fire),keyEquivalent:key)
        target=self
        if let mark {state=mark ? .on:.off}
    }
    required init(coder:NSCoder){fatalError()}
    @objc private func fire(){perform()}
}
@MainActor
private final class OrbView:NSView {
    override func draw(_ dirtyRect:NSRect) {
        let center=CGPoint(x:bounds.midX,y:bounds.midY)
        let pts=[(0,18),(5,7),(17,5),(9,-4),(11,-16),(0,-10),(-11,-16),(-9,-4),(-17,5),(-5,7)]
        let star=NSBezierPath()
        for (i,p) in pts.enumerated() {
            let x=CGPoint(x:center.x+CGFloat(p.0),y:center.y+CGFloat(p.1))
            if i==0{star.move(to:x)}else{star.line(to:x)}
        }
        star.close()
        let shadow=NSShadow();shadow.shadowOffset=CGSize(width:0,height:-2)
        shadow.shadowColor=NSColor.systemOrange.withAlphaComponent(0.62);shadow.shadowBlurRadius=7;shadow.set()
        star.lineWidth=3;star.lineJoinStyle = .round
        NSColor(calibratedRed:1,green:0.82,blue:0.18,alpha:1).setFill();star.fill()
        NSColor(calibratedRed:1,green:0.97,blue:0.82,alpha:1).setStroke();star.stroke()
        NSColor.white.setFill()
        NSBezierPath(ovalIn:NSRect(x:center.x-5,y:center.y+1,width:5,height:5)).fill()
    }
}

@MainActor
final class Nest:NSObject,ObservableObject,NSMenuDelegate {
    let engine:Engine
    let testing:Bool
    let sound=Chimes()
    let testBegan=CACurrentMediaTime()
    let preview:[Animator] = Friend.allCases.map{Animator($0)}
    var profiling=false
    let director=Director()
    @Published var bay=false
    func openBay(){
        endGroup()
        director.begin(.touch,self)
        bay=true
    }
    func closeBay(){
        if bay {director.begin(.touch,self);bay=false}
    }
    var pets=[Companion]()
    var studio:StudioController?
    var status:NSStatusItem?
    @Published var selected:Friend = .peach { didSet { if oldValue != selected { orbit = .zero; current = .idle; store("actor",selected.rawValue) } } }
    @Published var edition:Edition = .pixel {didSet {store("edition",edition.rawValue);if edition == .toy {loadToys()};orbit = .zero}}
    @Published var size=0.82 {didSet{store("size",size)}}
    @Published var auto=true {didSet{store("auto",auto)}}
    @Published var follow=true {didSet{store("follow",follow)}}
    @Published var wander=false {didSet{store("wander",wander)}}
    @Published var soundOn=false {didSet{sound.enabled=soundOn;store("sound",soundOn)}}
    @Published var passThrough=false
    @Published var shown:Set<Friend>=Set(Friend.allCases)
    @Published var current:Move = .idle
    @Published var fps=0
    @Published var refresh=60
    @Published var message:String=""
    @Published var album:Int=0
    @Published var inGroup=false
    @Published private(set) var presenting=false
    @Published var loopPreview=false
    var orbit=Point.zero
    var ballPoint:Point?
    private var ball:PetPanel?
    private(set) var groupStart:Double=0
    private enum GroupMode:String {case relay="星星接力", ensemble="一起合奏", lineup="排排站"}
    private var groupMode=GroupMode.ensemble
    var groupTitle:String {groupMode.rawValue}
    private var groupLayout:(positions:[Point],visible:Set<Friend>)?
    var studioOnlyGroup:Bool {inGroup && groupLayout == nil}
    private var animationBurst:NSObjectProtocol?
    private var activeUntil:Double=0
    // A short scheduling hint only while interacting. The OS remains free to
    // sleep the display and machine. The idle breathing loop does not renew it.
    func interacting(_ now:Double) {
        activeUntil=now+1.2
        guard animationBurst == nil else{return}
        animationBurst=ProcessInfo.processInfo.beginActivity(
            options:[.userInitiatedAllowingIdleSystemSleep,.latencyCritical],
            reason:"三小只 · 触摸与动作同步")
        releaseWhenQuiet()
    }
    private func releaseWhenQuiet(){
        let remaining=activeUntil-CACurrentMediaTime()
        if remaining>0 && animationBurst != nil {
            DispatchQueue.main.asyncAfter(deadline:.now()+min(remaining+0.05,1.6)) {[weak self] in self?.releaseWhenQuiet()}
        } else if let activity=animationBurst {
            ProcessInfo.processInfo.endActivity(activity);animationBurst=nil
        }
    }
    private var step = -1
    private var feedbackNonce=0
    private var thumbs=[String:NSImage]()
    private let prefs=UserDefaults.standard
    init(_ renderer:Engine,testing:Bool=false){
        self.testing=testing;engine=renderer;super.init()
        if !testing {
            prefs.register(defaults:["actor":0,"edition":"pixel","size":0.82,"auto":true,"follow":true,"wander":false,"sound":false])
            selected=Friend(rawValue:prefs.integer(forKey:"actor")) ?? .peach
            size=min(1.75,max(0.49,prefs.double(forKey:"size")))
            auto=prefs.bool(forKey:"auto")
            follow=prefs.bool(forKey:"follow")
            wander=prefs.bool(forKey:"wander")
            soundOn=prefs.bool(forKey:"sound")
            if let raw=prefs.string(forKey:"edition"),let kind=Edition(rawValue:raw) {edition=kind}
            if let array=prefs.array(forKey:"companions") as? [Int],!array.isEmpty {
                shown=Set(array.compactMap{Friend(rawValue:$0)})
            }
        }
        if edition == .toy {loadToys()}
        sound.enabled=soundOn
    }
    func loadToys() { for id in Friend.allCases {engine.load(id)} }
    func store(_ key:String,_ value:Any) {if !testing {prefs.set(value,forKey:key)}}
    func start() {
        guard pets.isEmpty else{return}
        pets=Friend.allCases.map{Companion($0,self)}
        arrange(save:false)
        if !testing,let pos=prefs.dictionary(forKey:"positions") as? [String:[Double]] {
            for pet in pets {
                guard let xy=pos[pet.id.slug],xy.count==2,xy[0].isFinite,xy[1].isFinite else{continue}
                let q=Point(Float(xy[0]),Float(xy[1]))
                if NSScreen.screens.contains(where:{$0.visibleFrame.contains(CGPoint(q))}) {pet.reset(q)}
            }
        }
        syncDesktop()
        if !testing {installMenu()}
    }
    private func syncDesktop() {
        for p in pets {p.show(!presenting && shown.contains(p.id))}
    }
    // Presentation is transient. Preserve the selected subset, positions and
    // size. Never persist "hide all" for a window-only demonstration.
    func presentInStudio(_ on:Bool) {
        guard on != presenting else {return}
        if on && !testing {revealStudio()}
        if !on && studioOnlyGroup {endGroup()}
        presenting=on
        if on && groupLayout != nil {
            // The preview timeline continues even if a relay is already live.
            restoreDesktop(keepLineup:false)
        } else {
            syncDesktop()
        }
    }
    func studioClosed() {
        if studioOnlyGroup {endGroup()}
        if presenting {presentInStudio(false)}
        closeBay()
    }
    func installMenu(){
        let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.image=NSImage(systemSymbolName:"pawprint.fill",accessibilityDescription:"三小只")
        item.button?.image?.isTemplate=true
        item.button?.toolTip="三小只 · 宠物小屋"
        let m=NSMenu();m.delegate=self;compose(m,pet:nil);item.menu=m;status=item
    }
    func shutdown(){
        activeUntil=0;releaseWhenQuiet()
        endGroup()
        savePositions()
        for pet in pets {pet.view.detach();pet.panel.orderOut(nil)}
        if let s=status {NSStatusBar.system.removeStatusItem(s)}
        sound.stop()
    }
    func savePositions() {
        guard !testing && !inGroup else{return}
        var pos=[String:[Double]]()
        for p in pets {pos[p.id.slug]=[Double(p.baseline.x),Double(p.baseline.y)]}
        store("positions",pos)
    }
    // Logical silhouette widths including the moving paws and Mo Heng's tail.
    // The transparent margins of the panels may overlap, the runners should not.
    func walkLimit(_ pet:Companion,toward goal:Point)->Point {
        let start=pet.baseline
        var end=pet.constrain(goal)
        let dir:Float=end.x>start.x ? 1:-1
        let gap=170*pet.scale
        for other in pets where other !== pet && other.visible {
            let p=other.baseline
            guard abs(p.y-start.y)<174*pet.scale, (p.x-start.x)*dir>0 else {continue}
            let room=max(0,(p.x-start.x)*dir-gap)
            if (end.x-start.x)*dir>room {end.x=start.x+dir*room}
        }
        return end
    }
    func arrange(save:Bool=true,on screen:NSScreen?=nil){
        guard let s=screen ?? NSScreen.main else{return}
        let v=s.visibleFrame,step=min(Float(v.width/3.42),Float(size)*180)
        let y=Float(v.minY)+Float(18*size)
        let anchor=Float(v.maxX)-Float(108*size)-20
        for p in pets {
            let x=anchor-Float(2-p.id.rawValue)*step
            p.reset(Point(x,y))
        }
        if save {savePositions()}
    }
    func resize(_ value:Double){
        let k=min(1.65,max(0.50,value))
        if abs(k-size)<0.0002 {return}
        let previous=size
        size=k
        if !pets.isEmpty {
            let anchor=pets.last!.baseline
            let aligned=pets.allSatisfy{abs($0.baseline.y-anchor.y)<5} &&
                abs(Double(pets[1].baseline.x-pets[0].baseline.x)-180*previous)<5
            if aligned {arrange()} else {for p in pets {p.refit()};savePositions()}
        }
    }
    func toggle(_ id:Friend) {
        endGroup()
        if shown.contains(id) {shown.remove(id)} else {shown.insert(id)}
        pets[id.rawValue].show(!presenting && shown.contains(id))
        store("companions",shown.map{$0.rawValue})
    }
    func all(_ show:Bool=true) {
        endGroup()
        shown=show ? Set(Friend.allCases):[]
        syncDesktop()
        store("companions",shown.map{$0.rawValue})
    }
    func cue(_ move:Move)->ChimeCue? {
        switch move {
        case .jump,.bounce,.flip:return .jump
        case .pat,.snuggle,.tickle,.shy,.agree,.clap:return .touch
        case .eat:return .eat
        case .sleep,.yawn:return .sleep
        case .charm,.flourish,.twirl,.dance,.float:return .sparkle
        case .pass,.juggle,.catchBall:return .toss
        case .celebrate:return .finish
        case .wave,.bow,.listen:return .greet
        default:return nil
        }
    }
    func play(_ move:Move,for id:Friend, at stamp:Double?=nil) {
        endGroup()
        let now=stamp ?? CACurrentMediaTime()
        if selected != id {selected=id}
        current=move
        if move != .idle && move != .sleep {interacting(now)}
        if let c=cue(move){sound.play(id,c)}
        preview[id.rawValue].trigger(move,now:now,loop:loopPreview && move != .idle,instant:move == .idle)
        guard !presenting else {return}
        let p=pets[id.rawValue]
        if !shown.contains(id) {
            if studio?.window?.isVisible == true {return}
            toggle(id)
        }
        if move == .left || move == .right {
            let d:Float=move == .left ? -1:1
            let end=walkLimit(p,toward:p.baseline+Point(d*299*Float(size),0))
            if abs(end.x-p.baseline.x)<22*p.scale {p.play(move,at:now)}
            else {p.walk(to:end,now:now)}
        } else {p.play(move,at:now)}
    }
    func greetNeighbor(of pet:Companion,now:Double) {
        guard !inGroup else {return}
        let start=pet.baseline
        let neighbors=pets.filter{$0.visible && $0 !== pet}
        func touches(_ a:Point,_ b:Point)->Bool {
            let d=simd_abs(a-b)/pet.scale
            return d.x<151 && d.y<170 && (d.x<112 || d.y<90)
        }
        guard let near=neighbors.filter({touches(start,$0.baseline)}).min(by:{
            simd_distance_squared(start,$0.baseline)<simd_distance_squared(start,$1.baseline)
        }) else {return}
        // Never fix an overlap by dropping onto the third pet or off the edge.
        // Prefer the nearest available spot and leave both neighbors in place.
        var best:Point?,distance=Float.infinity
        for other in neighbors {
            let p=other.baseline
            for delta in [Point(158,0),Point(-158,0),Point(0,178),Point(0,-178)] {
                let q=pet.constrain(p+delta*pet.scale)
                let cost=simd_distance_squared(q,start)
                if cost<distance && !neighbors.contains(where:{touches(q,$0.baseline)}) {
                    distance=cost;best=q
                }
            }
        }
        if let best {pet.reset(best)}
        pet.play(.snuggle,at:now);near.play(.wave,at:now);sound.play(pet.id,.greet)
    }
    func lineUp() {
        if presenting {
            closeBay();endGroup()
            groupMode = .lineup
            groupStart=CACurrentMediaTime()
            for a in preview {a.trigger(.idle,now:groupStart,instant:true)}
            orbit = .zero;current = .idle;inGroup=true
            return
        }
        all();arrange()
        orbit = .zero;current = .idle
        for a in preview {a.trigger(.idle,now:CACurrentMediaTime(),instant:true)}
    }
    func group(relay:Bool) {
        closeBay();endGroup()
        if !presenting && !shown.isEmpty {
            groupLayout=(pets.map{$0.baseline},shown)
            shown=Set(Friend.allCases)
            arrange(save:false)
            syncDesktop()
        } else if !testing {
            revealStudio()
        }
        groupMode=relay ? .relay:.ensemble
        for a in preview {a.trigger(.idle,now:CACurrentMediaTime(),instant:true)}
        groupStart=CACurrentMediaTime()+0.06
        step = -1;inGroup=true
        if relay {
            current = .pass
            if !studioOnlyGroup {
                let orb=PetPanel(size:CGSize(width:54,height:54))
                orb.level=NSWindow.Level(rawValue:NSWindow.Level.floating.rawValue+1)
                orb.contentView=OrbView(frame:NSRect(x:0,y:0,width:54,height:54))
                orb.ignoresMouseEvents=true;ball=orb
            }
            tickGroup(groupStart)
        } else {
            current = .ensemble
            for id in Friend.allCases {performGroupMove(.ensemble,id,at:groupStart)}
            sound.ensemble()
        }
    }
    private func performGroupMove(_ move:Move,_ id:Friend,at now:Double) {
        if !studioOnlyGroup {pets[id.rawValue].play(move,at:now)}
        preview[id.rawValue].trigger(move,now:now)
    }
    func tickGroup(_ now:Double) {
        guard inGroup,groupMode != .lineup else {return}
        let t=max(0,now-groupStart)
        if groupMode == .ensemble {
            if t>6.02 {endGroup()}
            return
        }
        guard let beat=RelayBeat(t) else {
            if step != 4 {
                step=4;ball?.orderOut(nil);ball=nil;ballPoint=nil
                for id in Friend.allCases {performGroupMove(.celebrate,id,at:now)}
                current = .celebrate
                sound.play(.peach,.finish)
            }
            if t>=RelayBeat.duration+Double(Move.celebrate.duration) {endGroup()}
            return
        }
        let k=beat.index
        let segment=groupStart+beat.start
        if k != step {
            step=k
            performGroupMove(.pass,beat.source,at:segment)
            performGroupMove(.catchBall,beat.destination,at:segment+0.52)
            sound.play(beat.source,.toss)
        }
        guard !studioOnlyGroup else {return}
        let origin=pets[beat.source.rawValue],next=pets[beat.destination.rawValue]
        let q=beat.location(origin.baseline,next.baseline,scale:Float(size))
        ballPoint=q
        if let b=ball {
            b.setFrameOrigin(CGPoint(q-Point(27,27)))
            if !b.isVisible {b.orderFrontRegardless()}
        }
    }
    private func restoreDesktop(keepLineup:Bool) {
        ball?.orderOut(nil);ball=nil;ballPoint=nil
        guard let layout=groupLayout else {return}
        groupLayout=nil
        if !keepLineup {
            shown=layout.visible
            for p in pets {p.reset(layout.positions[p.id.rawValue])}
            syncDesktop()
        } else {
            store("companions",shown.map{$0.rawValue})
            savePositions()
            for p in pets {p.play(.idle,at:CACurrentMediaTime())}
        }
    }
    func endGroup(keepLineup:Bool=false) {
        guard inGroup else {return}
        inGroup=false
        restoreDesktop(keepLineup:keepLineup)
        step = -1
        sound.stop()
        current = .idle
        for a in preview {a.trigger(.idle,now:CACurrentMediaTime())}
    }
    func groupFrame(_ now:Double,_ size:CGSize,_ dpi:CGFloat)->LiveFrame {
        let width=Float(size.width),h=Float(size.height),s=width/552
        let t=max(0,now-groupStart)
        let beat=groupMode == .relay ? RelayBeat(t):nil
        let points=groupMode == .lineup
            ? [Point(width*0.19,h*0.74),Point(width*0.50,h*0.74),Point(width*0.81,h*0.74)]
            : [Point(width*0.19,h*0.66),Point(width*0.50,h*0.78),Point(width*0.81,h*0.66)]
        let pos=beat.map { item -> Point in
            let from=points[item.source.rawValue],to=points[item.destination.rawValue]
            return item.location(Point(from.x,-from.y),Point(to.x,-to.y),scale:s)
        }
        var trio=[(Friend,Pose,Stage)]()
        for id:Friend in [.peach,.ink,.blue] {
            let anchor=points[id.rawValue]
            let vector=pos.map {($0-Point(anchor.x,-anchor.y))/s} ?? .zero
            let target=pos == nil ? .zero:(vector-Point(0,104))/65
            let sample=preview[id.rawValue].update(now,target:target)
            var marks=sample.marks
            if let beat, id == .blue {marks+=beat.marks(vector,21)}
            let stage=Stage(x:anchor.x,y:anchor.y,scale:s,strandRatio:clamp(s*0.43,0.38,1),marks:marks,edition:edition)
            trio.append((id,sample.pose,stage))
        }
        return LiveFrame(actor:trio[0].0,pose:trio[0].1,stage:trio[0].2,others:Array(trio.dropFirst()))
    }
    func alert(_ text:String){
        feedbackNonce+=1
        let ticket=feedbackNonce
        message=text
        DispatchQueue.main.asyncAfter(deadline:.now()+2.7){[weak self] in
            if self?.feedbackNonce==ticket {self?.message=""}
        }
    }
    func openStudio(_ id:Friend?=nil) {
        if let id {selected=id}
        closeBay()
        revealStudio()
    }
    // A Finder reopen, including one forwarded from another copy, must not
    // reset the current performance or change the user's selected character.
    func revealStudio() {
        if studio==nil {studio=StudioController(self)}
        if NSApp.isHidden {NSApp.unhide(nil)}
        if studio?.window?.isMiniaturized == true {studio?.window?.deminiaturize(nil)}
        studio?.showWindow(nil)
        NSApp.activate(ignoringOtherApps:true)
        studio?.window?.makeKeyAndOrderFront(nil)
    }
    func context(_ pet:Companion,event:NSEvent) {
        selected=pet.id
        let menu=NSMenu()
        compose(menu,pet:pet.id)
        NSMenu.popUpContextMenu(menu,with:event,for:pet.view)
    }
    func menuNeedsUpdate(_ menu:NSMenu){compose(menu,pet:nil)}
    private func compose(_ menu:NSMenu,pet:Friend?){
        menu.removeAllItems()
        let id=pet ?? selected
        menu.addItem(MenuButton("打开宠物小屋",key:""){[weak self] in self?.openStudio(pet)})
        menu.addItem(MenuButton("星屿湾小剧场"){[weak self] in self?.openStudio();self?.openBay()})
        menu.addItem(MenuButton(presenting ? "结束演示":"演示模式"){[weak self] in
            guard let self else {return}
            self.presentInStudio(!self.presenting)
        })
        if pet != nil {
            menu.addItem(.separator())
            for m:Move in [.charm,.eat,.juggle,.sleep,.idle] {
                menu.addItem(MenuButton(m.title(id)){[weak self] in self?.play(m,for:id)})
            }
            menu.addItem(MenuButton("收起"+id.name){[weak self] in self?.toggle(id)})
        } else if !presenting {
            let choose=NSMenuItem(title:"桌上伙伴",action:nil,keyEquivalent:"")
            let list=NSMenu()
            for actor in Friend.allCases {
                list.addItem(MenuButton(actor.name,mark:shown.contains(actor)){[weak self] in self?.toggle(actor)})
            }
            choose.submenu=list;menu.addItem(choose)
            menu.addItem(MenuButton(shown.isEmpty ? "显示全部":"暂时隐藏全部"){[weak self] in
                if let self {self.all(self.shown.isEmpty)}
            })
        }
        menu.addItem(.separator())
        for mode in Edition.allCases {
            menu.addItem(MenuButton(mode.name,mark:edition==mode){[weak self] in self?.edition=mode})
        }
        menu.addItem(.separator())
        menu.addItem(MenuButton("排排站"){[weak self] in self?.lineUp()})
        menu.addItem(MenuButton("星星接力"){[weak self] in self?.group(relay:true)})
        menu.addItem(MenuButton("一起合奏"){[weak self] in self?.group(relay:false)})
        if inGroup {menu.addItem(MenuButton("结束合演"){[weak self] in self?.endGroup()})}
        menu.addItem(.separator())
        menu.addItem(MenuButton("看向鼠标",mark:follow){[weak self] in self?.follow.toggle()})
        menu.addItem(MenuButton("偶尔自己活动",mark:auto){[weak self] in self?.auto.toggle()})
        menu.addItem(MenuButton("自由散步",mark:wander){[weak self] in self?.wander.toggle()})
        menu.addItem(MenuButton("鼠标穿透",mark:passThrough){[weak self] in self?.passThrough.toggle()})
        menu.addItem(MenuButton("互动音效",mark:soundOn){[weak self] in self?.soundOn.toggle();self?.sound.play(id,.touch)})
        menu.addItem(.separator())
        menu.addItem(MenuButton("退出三小只",key:"q"){NSApp.terminate(nil)})
    }
    func thumbnail(_ id:Friend)->NSImage {
        let key=id.slug+edition.rawValue
        if let im=thumbs[key] {return im}
        let target=Target(),tex=engine.texture(242,244)
        let stage=Stage(x:121,y:224,scale:1.225,shadow:false,edition:edition)
        let cb=engine.render(target:target,to:tex,actors:[(id,Pose(),stage)])
        cb.commit();cb.waitUntilCompleted()
        let im=NSImage(cgImage:imageFromTexture(tex),size:NSSize(width:121,height:122))
        thumbs[key]=im
        return im
    }
    func savePhoto() {
        let id=selected
        let stamp=CACurrentMediaTime()
        let isGroup=inGroup
        let target=Target(),tex=engine.texture(isGroup ? 1656:1024,isGroup ? 1140:1056)
        let frame:LiveFrame
        if isGroup {frame=groupFrame(stamp,CGSize(width:tex.width,height:tex.height),3)}
        else {
            let actor=preview[id.rawValue].update(stamp)
            let s=Stage(x:512,y:946,scale:4,yaw:orbit.x,elevation:orbit.y,shadow:false,marks:actor.marks,edition:edition)
            frame=LiveFrame(actor:id,pose:actor.pose,stage:s)
        }
        let actors=frame.actors.map { id,p,s in
            var clean=s;clean.shadow=false
            return (id,p,clean)
        }
        let cb=engine.render(target:target,to:tex,actors:actors)
        cb.commit();cb.waitUntilCompleted()
        let save=NSSavePanel();save.allowedContentTypes=[.png];save.canCreateDirectories=true
        save.nameFieldStringValue=(isGroup ? "三小只合照":id.name)+"-"+edition.short+"-"+current.title(id)+".png"
        guard let window=studio?.window else{return}
        save.beginSheetModal(for:window){[weak self] reply in
            guard reply == .OK,let path=save.url?.path else{return}
            do {try writePNG(imageFromTexture(tex),path);self?.alert("已保存透明照片")}
            catch { self?.alert("保存失败，检查所选文件夹的权限") }
        }
    }
}
