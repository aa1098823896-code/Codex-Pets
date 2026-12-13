import AppKit
import simd
import QuartzCore

@MainActor
final class PetPanel:NSPanel {
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}
    init(size:CGSize) {
        super.init(contentRect:NSRect(origin:.zero,size:size),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        isFloatingPanel=true
        becomesKeyOnlyIfNeeded=true
        isOpaque=false;hasShadow=false
        backgroundColor = .clear
        level = .floating
        collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
        ignoresMouseEvents=true
        isReleasedWhenClosed=false
        hidesOnDeactivate=false
        animationBehavior = .none
        isMovable=false
        isMovableByWindowBackground=false
        isExcludedFromWindowsMenu=true
    }
    override func constrainFrameRect(_ frameRect:NSRect,to screen:NSScreen?) -> NSRect {frameRect}
}
extension CGPoint {
    var float2:Point {Point(Float(x),Float(y))}
    init(_ p:Point) {self.init(x:CGFloat(p.x),y:CGFloat(p.y))}
}
@MainActor
final class Companion {
    unowned let nest:Nest
    let id:Friend
    let view:LiveView
    let panel:PetPanel
    let animator:Animator
    var yaw:Float=0
    var elevation:Float=0
    var lastFrame=MotionFrame(pose:Pose(),marks:[],move:.idle,localTime:0)
    private let hitGrid=PixelGrid()
    private var attention=Attention()
    private var foot:Point = .zero
    private var target:Point?
    private var flight:Flight?
    private var lastTick:Double=0
    private var pressAt:Double?
    private var pressScreen=Point.zero
    private var pressFoot=Point.zero
    private var pressYaw:Float=0
    private var pressElevation:Float=0
    private var pressSpot=Point.zero
    private var lastPointer=Point.zero
    private var velocity=Point.zero
    private var lastDrag:Double=0
    private var dragged=false
    private var turned=false
    private var snuggled=false
    private var oldHover=Point.zero
    private var lastDir:Float=0
    private var lastStroke:Double=0
    private var strokes=0
    private var rotationReset:Double=0
    private var destinationStart:Double=0
    private var destinationFrom=Point.zero
    private var travel:Double=0
    private var autoWalkAt:Double=0
    var scale:Float {Float(nest.size)}
    var baseline:Point { foot }
    var visible:Bool {panel.isVisible}
    var controlled:Bool {pressAt != nil || flight != nil || target != nil}
    init(_ id:Friend,_ nest:Nest) {
        self.id=id;self.nest=nest
        let sz=CGSize(width:252,height:264)
        panel=PetPanel(size:sz);panel.title=id.name
        view=LiveView(engine:nest.engine,frame:NSRect(origin:.zero,size:sz))
        animator=Animator(id)
        panel.contentView=view
        view.setAccessibilityLabel(id.name+"。点击头顶、脸颊或肚皮互动，按住可拖动，右键打开菜单。")
        view.onFrame={ [weak self] now,size,dpi in self?.render(now,size,dpi) }
        view.onPress={ [weak self] in self?.down($0) }
        view.onMove={ [weak self] in self?.drag($0) }
        view.onRelease={ [weak self] in self?.up($0) }
        view.onMenu={ [weak self] e in
            guard let self else{return}
            self.nest.context(self, event:e)
        }
        view.onZoom={ [weak self] e in
            guard let self else{return}
            self.nest.resize(self.nest.size+Double(e.magnification)*0.69)
        }
        view.onScroll={ [weak self] e in
            guard let self else{return}
            if e.modifierFlags.contains(.command) {
                self.nest.resize(self.nest.size+Double(e.scrollingDeltaY)*0.008)
            } else {
                let v=abs(e.scrollingDeltaX)>abs(e.scrollingDeltaY) ? e.scrollingDeltaX:e.scrollingDeltaY
                self.yaw+=Float(v)*(e.hasPreciseScrollingDeltas ? 0.013:0.15)
                self.rotationReset=CACurrentMediaTime()+1.08
            }
        }
        animator.trigger(.idle,now:CACurrentMediaTime(),instant:true)
        autoWalkAt=CACurrentMediaTime()+Double.random(in:18...40)
    }
    func limits(_ screen:NSScreen)->(Point,Point) {
        let v=screen.visibleFrame
        let dx=min(93*scale,Float(v.width)*0.45)
        let bottom=Float(v.minY)+max(8,12*scale)
        return (Point(Float(v.minX)+dx,bottom),Point(Float(v.maxX)-dx,max(bottom,Float(v.maxY)-219*scale)))
    }
    func screen(at point:Point)->NSScreen? {
        NSScreen.screens.first{$0.frame.contains(CGPoint(point))} ?? panel.screen ?? NSScreen.main
    }
    func constrain(_ q:Point)->Point {
        guard let s=screen(at:q) else {return q}
        let (lo,hi)=limits(s)
        return simd_clamp(q,lo,hi)
    }
    private func place(_ at:Point,resize:Bool=false) {
        foot=at
        let ratio=Float(panel.backingScaleFactor)
        let w=(252*scale).rounded(),h=(264*scale).rounded()
        let new=Point(at.x-w/2,at.y-25*scale)
        let origin=CGPoint((new*ratio).rounded(.toNearestOrAwayFromZero)/ratio)
        if resize {panel.setFrame(NSRect(origin:origin,size:CGSize(width:CGFloat(w),height:CGFloat(h))),display:true)}
        else if panel.frame.origin != origin {panel.setFrameOrigin(origin)}
    }
    func reset(_ place:Point) {
        cancelMovement()
        self.place(constrain(place),resize:true)
        animator.trigger(.idle,now:CACurrentMediaTime(),instant:true)
        yaw=0;elevation=0
    }
    func refit(){place(constrain(foot),resize:true);view.tune()}
    func show(_ on:Bool) {
        if on {panel.orderFrontRegardless();view.enabled=true;view.tune()}
        else {
            // A cancelled drag or walk has no later "release" frame to reset it.
            if animator.move == .carried || target != nil {
                animator.trigger(.idle,now:CACurrentMediaTime(),instant:true)
            }
            cancelMovement();view.enabled=false;panel.orderOut(nil)
        }
    }
    func cancelMovement() {
        velocity = .zero;animator.drag = .zero;flight=nil;target=nil
        dragged=false;snuggled=false;turned=false;pressAt=nil
    }
    func walk(to q:Point, now:Double) {
        cancelMovement()
        let point=constrain(q)
        let dx=point.x-foot.x
        if simd_distance(foot,point)<1 {return}
        destinationFrom=foot;destinationStart=now;target=point
        travel=Double(clamp(simd_distance(foot,point)/(scale*258),0.52,2.4))
        animator.trigger(dx>=0 ? .right:.left,now:now,loop:true)
    }
    func play(_ move:Move, at now:Double, loop:Bool=false) {
        if pressAt == nil {cancelMovement()}
        animator.trigger(move,now:now,loop:loop)
        autoWalkAt=now+Double.random(in:34...72)
    }
    func local(_ screenPoint:Point)->Point { (screenPoint-foot)/scale }
    func contains(_ q:Point)->Bool {
        let p=lastFrame.pose
        let n=TouchMap.point(q,p)
        if nest.edition == .pixel {return TouchMap.solid(n,in:hitGrid)}
        let center:Point
        let dims:Point
        if id == .ink {
            center=Point(-14*(1-abs(p.run))+p.run*21-28*p.lean,98-16*p.crouch-43*p.sleep-11*p.sit)
            dims=Point(63,55)
        } else {
            center=Point(-65*p.lean+p.lookX*7,109-16*p.crouch-p.sit*10-p.sleep*11)
            dims=Point(66,50)
        }
        let h=(n-center)/dims
        if simd_length_squared(h)<=1.05 {return true}
        let b=(n-Point(0,id == .ink ? 39:36))/(id == .ink ? Point(57,45):Point(40,42))
        if simd_length_squared(b)<1.04 && n.y>=0 {return true}
        if id == .ink && n.x>32 && n.x<78 && n.y>36 && n.y<83 {return true}
        if id == .ink && n.y>134 && n.y<163 && abs(n.x-center.x)<10 {return true}
        return false
    }
    private func down(_ event:NSEvent) {
        if event.modifierFlags.contains(.control) {nest.context(self,event:event);return}
        nest.endGroup(keepLineup:true)
        cancelMovement()
        let now=CACurrentMediaTime()
        if event.clickCount>=2 {
            nest.play(.jump,for:id);return
        }
        pressAt=now
        pressScreen=NSEvent.mouseLocation.float2
        pressFoot=foot;pressSpot=local(pressScreen)
        lastDrag=now;lastPointer=pressScreen
        pressYaw=yaw;pressElevation=elevation
        turned=event.modifierFlags.contains(.option)
        if animator.move == .sleep {nest.play(.yawn,for:id);pressAt=nil}
    }
    private func drag(_ e:NSEvent) {
        guard pressAt != nil else{return}
        let pos=NSEvent.mouseLocation.float2
        let delta=pos-pressScreen
        if turned {
            yaw=pressYaw+delta.x*0.018
            elevation=clamp(pressElevation-delta.y*0.007,-0.41,0.41)
            return
        }
        if !dragged && simd_length_squared(delta)<19 {return}
        let now=CACurrentMediaTime()
        if !dragged {
            dragged=true;animator.trigger(.carried,now:now)
            nest.sound.play(id,.toss)
        }
        let dt=Float(max(1/240,now-lastDrag))
        let instant=(pos-lastPointer)/dt
        velocity+=(instant-velocity)*min(1,dt*34)
        lastPointer=pos;lastDrag=now;animator.drag=velocity/1100
        place(constrain(pressFoot+delta))
    }
    private func up(_ e:NSEvent) {
        guard pressAt != nil else{return}
        pressAt=nil
        let now=CACurrentMediaTime()
        if turned {rotationReset=now+1.4;turned=false;return}
        if dragged {
            dragged=false;animator.drag = .zero
            let v=velocity*Float(exp(-max(0,now-lastDrag)*12))
            let speed=simd_length(v)
            if speed>540 {
                toss(v*min(1,1740/speed))
            } else {
                animator.trigger(.land,now:now)
                nest.greetNeighbor(of:self,now:now)
                nest.savePositions()
            }
            return
        }
        if snuggled {snuggled=false;return}
        let gesture=TouchMap.response(pressSpot,id,lastFrame.pose)
        nest.play(gesture,for:id)
    }
    func toss(_ impulse:Point) {
        target=nil
        flight=Flight(center:foot,velocity:impulse)
        animator.trigger(.carried,now:CACurrentMediaTime())
    }
    func updateInteraction(_ now:Double, _ delta:Float, _ cursor:Point) {
        if let start=pressAt, !dragged && !turned && !snuggled && now-start>0.53 {
            snuggled=true
            animator.trigger(.snuggle,now:now);nest.sound.play(id,.touch)
        }
        if var body=flight,let s=screen(at:foot) {
            let (lo,hi)=limits(s)
            body.advance(delta,lower:lo,upper:hi);place(body.center)
            animator.drag=body.velocity/1000
            if body.done {
                flight=nil;animator.drag = .zero;animator.trigger(.land,now:now)
                nest.greetNeighbor(of:self,now:now);nest.savePositions()
            } else {flight=body}
        } else if let to=target {
            let u=Float((now-destinationStart)/travel)
            let f=smooth(0,1,u)
            let proposed=destinationFrom+(to-destinationFrom)*f
            // Another character can start running or be dropped in the way.
            let safe=nest.walkLimit(self,toward:proposed)
            place(safe)
            if u>=1 || safe != proposed {
                target=nil;animator.trigger(.idle,now:now)
                nest.savePositions()
            }
        }
        if !turned && now>rotationReset && (yaw != 0 || elevation != 0) {
            yaw=atan2(sin(yaw),cos(yaw))*expf(-delta*6.35)
            elevation*=expf(-delta*6.35)
            if abs(yaw)<0.001 {yaw=0}
            if abs(elevation)<0.001 {elevation=0}
        }
        let mouse=local(cursor)
        let inShape=contains(mouse)
        let shouldIgnore=nest.passThrough || (!inShape && pressAt == nil) || flight != nil
        if panel.ignoresMouseEvents != shouldIgnore {panel.ignoresMouseEvents=shouldIgnore}
        if inShape && mouse.y>98 && pressAt == nil && !shouldIgnore && animator.move == .idle {
            let dx=mouse.x-oldHover.x
            if abs(dx)>2.2 && abs(dx)<36 {
                if dx*lastDir<0 && now-lastStroke<0.86 {strokes+=1}
                if now-lastStroke>=0.86 {strokes=0}
                lastDir=dx;lastStroke=now
                if strokes>=3 {
                    animator.trigger(.pat,now:now);strokes=0;nest.sound.play(id,.touch)
                }
            }
        }
        oldHover=mouse
        if nest.wander && now>autoWalkAt && !controlled && animator.move == .idle && !nest.inGroup && !nest.testing {
            autoWalkAt=now+Double.random(in:31...68)
            let d:Float=Bool.random() ? 1:-1
            let dest=nest.walkLimit(self,toward:foot+Point(d*Float.random(in:82...259),0))
            if abs(dest.x-foot.x)>=22*scale {walk(to:dest,now:now)}
        }
    }
    private func render(_ now:Double,_ size:CGSize,_ dpi:CGFloat)->LiveFrame? {
        let delta=Float(min(0.10,max(0,now-lastTick)));lastTick=now
        let cursor=NSEvent.mouseLocation.float2
        updateInteraction(now,delta,cursor)
        if id == .peach {nest.tickGroup(now)}
        var gaze=Point.zero
        let to=nest.ballPoint ?? cursor
        let v=(to-foot)-Point(0,108*scale)
        let r=simd_length(v)
        if nest.ballPoint != nil {gaze=v/max(51,r)}
        else if nest.follow && !nest.passThrough && pressAt == nil && !nest.testing {
            let strength=smooth(17,68,r)*smooth(460,185,r)
            gaze=v/max(1,r)*strength*0.89*attention.weight(cursor,at:now)
        }
        if nest.profiling {
            let t=Float(now-nest.testBegan)+Float(id.rawValue)*0.52
            gaze=Point(sin(t*3.3),cos(t*3.3))
        }
        if controlled || nest.inGroup || simd_length_squared(gaze)>0.01 || (animator.move != .idle && animator.move != .sleep) {nest.interacting(now)}
        lastFrame=animator.update(now,target:gaze,auto:nest.auto && !nest.testing && !nest.inGroup && !controlled)
        let quality=clamp(scale*Float(dpi)*0.43,0.34,1)
        let st=Stage(x:Float(size.width)*0.5,y:Float(size.height)-25*Float(dpi)*scale,
                     scale:Float(dpi)*scale,yaw:yaw,elevation:elevation,shadow:true,
                     strandRatio:quality,marks:lastFrame.marks,edition:nest.edition,hitGrid:hitGrid)
        return LiveFrame(actor:id,pose:lastFrame.pose,stage:st)
    }
}
