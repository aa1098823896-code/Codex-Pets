import AppKit
import Foundation
import Metal
import QuartzCore
import simd

@main @MainActor struct InteractionChecks {
    static func main() throws {
        let host=NSApplication.shared
        host.setActivationPolicy(.prohibited)
        let e=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
        let nest=Nest(e,testing:true)
        let program=nest.director
        precondition(nest.edition == .pixel && !nest.sound.enabled && !nest.wander)
        let size=CGSize(width:1536,height:864)
        let target=Target(),tex=e.texture(1536,864)
        var rows=[[String:Any]]()
        var verified=0
        func render(_ frame:LiveFrame,_ file:String?=nil) throws {
            precondition(frame.actors.count==3)
            let cb=e.render(target:target,to:tex,actors:frame.actors,gardenTime:frame.gardenTime)
            cb.commit();cb.waitUntilCompleted()
            if let error=cb.error {throw error}
            if let file {try writePNG(imageFromTexture(tex),"Build/"+file+".png")}
            verified+=1
        }
        for skin in Edition.allCases {
            nest.edition=skin
            for act in Act.allCases {
                let base=CACurrentMediaTime()
                program.begin(act,nest,at:base)
                let f=program.frame(base,size,nil,nest)
                try render(f)
                if act == .rain {
                    var last=0
                    for i in 0...1200 {
                        let t=Double(i)/60
                        let tick=program.frame(base+t,size,nil,nest)
                        // Simulate a precise click on the gold face of each new falling star.
                        if let mark=tick.actors.last?.2.marks.first(where:{Int($0.aux.x)==6 && $0.xywh.z>18 && $0.color.y>0.70}) {
                            let center=Bay.foot(.ink)+Point(mark.xywh.x,-mark.xywh.y)*Bay.scale
                            program.touch(center,1,nest,at:base+t)
                            program.touch(center,0,nest,at:base+t)
                        }
                        precondition(program.points>=last && program.points<=last+1)
                        last=program.points
                        if i%120==0 {try render(tick)}
                    }
                    precondition(last==StarGame.count && program.finished)
                    program.begin(.rain,nest,at:base+30)
                    _=program.frame(base+51,size,nil,nest)
                    precondition(program.finished && program.points==0)
                } else if act.concert {
                    for k in 1..<48 {
                        try autoreleasepool {
                            let stamp=base+act.length*Double(k)/48
                            let tick=program.frame(stamp,size,nil,nest)
                            precondition(tick.actors.allSatisfy{$0.2.edition==skin})
                            try render(tick,k==22 ? "show-\(skin.rawValue)-\(act.rawValue)":nil)
                        }
                    }
                    _=program.frame(base+act.length+0.10,size,nil,nest)
                    precondition(program.act == .touch)
                } else {
                    for id in Friend.allCases {
                        let tests:[(Point,Move)] = [(Point(0,148),.pat),(Point(43,102),.shy),(Point(0,99),.charm),(Point(0,40),.tickle),(Point(33,38),.wave),(Point(0,7),.bounce)]
                        for (idx,test) in tests.enumerated() {
                            let stamp=base+Double(idx+id.rawValue*tests.count)*6.5
                            _=program.frame(stamp,size,nil,nest)
                            let pos=Bay.foot(id)+Point(test.0.x,-test.0.y)*Bay.scale
                            program.touch(pos,1,nest,at:stamp)
                            precondition(program.note.contains((act == .feed ? Move.eat:test.1).title(id)))
                            let tick=program.frame(stamp+0.90,size,nil,nest)
                            try render(tick)
                        }
                    }
                }
                rows.append(["style":skin.rawValue,"mode":act.title,"ok":true])
            }
        }
        // No system events: these checks call only our own animation and hit-test state.
        var hits=0
        for id in Friend.allCases {
            let g=PixelGrid()
            for m:Move in [.idle,.flip,.jump,.dance,.float,.twirl] {
                for n in 0..<23 {
                    let t=Float(n)*m.duration/23
                    let p=Motion.sample(id,m,t,clock:t)
                    renderSprite(g,id:id,pose:p)
                    for j in stride(from:0,to:128*128,by:7) {
                        let x=Float((j%128-64)*2),y=Float((111-j/128)*2+1)-78
                        let screen=Point(x*cos(p.roll)-y*sin(p.roll),x*sin(p.roll)+y*cos(p.roll))+Point(p.sway,78+p.jump)
                        precondition(TouchMap.solid(TouchMap.point(screen,p),in:g)==(g.words[j] != 0))
                        hits+=1
                    }
                }
            }
        }
        var input=Attention()
        precondition(input.weight(.zero,at:100)==0)
        precondition(input.weight(Point(80,0),at:100.4)==1)
        precondition(input.weight(Point(80,0),at:104)==0)
        var catches=0
        for rate in [60,90,120,144,165,240] {
            for seed in 0..<18 {
                var g=StarGame(seed:seed)
                for i in 0...Int(StarGame.end*Double(rate)) {
                    let t=Double(i)/Double(rate)
                    for d in g.available(t) where d.age>0.50 {
                        precondition(g.hit(d.point,at:t)==d.owner)
                        precondition(g.hit(d.point,at:t)==nil)
                        catches+=1
                    }
                }
                precondition(g.caught.count==12)
            }
        }
        let orbit=Animator(.peach)
        orbit.trigger(.flip,now:10,loop:true)
        precondition(orbit.update(14).move == .flip)
        orbit.trigger(.idle,now:14,instant:true)
        precondition(orbit.update(14).pose.roll==0)
        var beam:Point?
        var maxStep:Float=0
        var passes=Set<Int>()
        for j in 0...748 {
            let item=RelayBeat(Double(j)/120)!
            let at=Bay.orb(item)
            passes.insert(item.index)
            if let prev=beam {maxStep=max(maxStep,simd_distance(prev,at))}
            precondition(at.x>=308 && at.x<=1228 && at.y>=133 && at.y<=572)
            beam=at
        }
        precondition(passes.count==4 && maxStep<20)
        // Exercise the native controller's temporary layout. Panels are empty
        // in this test process; no clicks, screen capture or preference writes.
        nest.pets=Friend.allCases.map {Companion($0,nest)}
        for p in nest.pets {p.panel.alphaValue=0}
        nest.arrange(save:false)
        let a=nest.pets[0]
        a.reset(a.baseline+Point(-50,62))
        let original=nest.pets.map{$0.baseline}
        nest.shown=[.peach,.ink]
        for mode in [true,false] {
            nest.group(relay:mode)
            let base=nest.groupStart
            precondition(nest.shown.count==3 && nest.inGroup)
            for step in 0...96 {
                let t=base+Double(step)*0.1
                nest.tickGroup(t)
                if nest.inGroup && step%4==0 {
                    let f=nest.groupFrame(t,CGSize(width:676,height:730),2)
                    precondition(f.actors.count==3)
                    let output=e.texture(676,730)
                    let cb=e.render(target:target,to:output,actors:f.actors)
                    cb.commit();cb.waitUntilCompleted()
                    precondition(cb.status == .completed)
                }
            }
            precondition(nest.shown == [.peach,.ink] && nest.pets.map{$0.baseline}==original)
            precondition(!nest.inGroup && nest.ballPoint==nil)
        }
        // A demo should be self-contained, even when started mid-relay.
        let visible:Set<Friend>=[.peach,.ink]
        func checkHidden() {
            precondition(nest.pets.allSatisfy{!$0.visible && !$0.view.enabled})
            precondition(nest.ballPoint==nil && host.windows.compactMap{$0 as? PetPanel}.allSatisfy{!$0.isVisible})
            precondition(nest.pets.map{$0.baseline}==original)
        }
        func checkRestored() {
            precondition(!nest.inGroup && !nest.presenting && nest.shown==visible)
            precondition(nest.pets.allSatisfy{$0.visible==visible.contains($0.id) && $0.view.enabled==$0.visible})
            precondition(nest.pets.map{$0.baseline}==original)
        }
        var soloCount=0,stageCount=0
        for style in Edition.allCases {
            nest.edition=style
            nest.presentInStudio(true)
            checkHidden()
            let initial=nest.pets.map{$0.animator.start}
            for id in Friend.allCases {
                for move in Move.categories.flatMap({$0.1}) {
                    nest.play(move,for:id)
                    precondition(nest.preview[id.rawValue].move==move && nest.current==move)
                    precondition(nest.shown==visible && nest.pets.map{$0.animator.start}==initial)
                    checkHidden()
                    soloCount+=1
                }
            }
            for relay in [true,false] {
                nest.group(relay:relay)
                precondition(nest.studioOnlyGroup)
                let start=nest.groupStart
                for k in 0...96 {
                    let now=start+Double(k)*0.1
                    if nest.studioOnlyGroup {nest.tickGroup(now)}
                    checkHidden()
                    if nest.inGroup && k%10==0 {
                        let frame=nest.groupFrame(now,CGSize(width:676,height:730),2)
                        precondition(frame.actors.count==3)
                        if relay && k<60 {precondition(frame.actors.contains{$0.2.marks.contains{Int($0.aux.x)==6}})}
                        stageCount+=1
                    }
                }
                precondition(!nest.inGroup && nest.presenting)
            }
            nest.lineUp()
            let row=nest.groupFrame(nest.groupStart,CGSize(width:676,height:730),2)
            precondition(nest.studioOnlyGroup && row.actors.count==3 && Set(row.actors.map{$0.2.y}).count==1)
            checkHidden()
            nest.openBay()
            precondition(nest.bay && !nest.inGroup)
            checkHidden()
            nest.studioClosed()
            precondition(!nest.bay)
            checkRestored()
            nest.group(relay:true)
            let start=nest.groupStart
            nest.tickGroup(start+0.8)
            precondition(nest.ballPoint != nil && !nest.studioOnlyGroup)
            nest.presentInStudio(true)
            checkHidden()
            precondition(nest.studioOnlyGroup && nest.groupStart==start)
            nest.tickGroup(start+3.0)
            checkHidden()
            nest.presentInStudio(false)
            checkRestored()
            nest.all(false)
            nest.group(relay:true)
            precondition(nest.studioOnlyGroup && !nest.presenting && nest.shown.isEmpty)
            checkHidden()
            nest.studioClosed()
            checkHidden()
            nest.toggle(.peach);nest.toggle(.ink)
            checkRestored()
        }
        precondition(soloCount==210)
        // Exercise the same positions and timing as real desktop movement.
        // These panels have alpha=0 so the test adds no visible characters.
        let screen=NSScreen.main!.visibleFrame
        let left=nest.pets[0],middle=nest.pets[1],right=nest.pets[2]
        var spacingChecks=0,ratios=[Double]()
        nest.passThrough=true
        for ratio in [0.5,0.82,1.0,1.65] {
            let s=Float(ratio)
            let half=min(220*s,Float(screen.width)*0.5-94*s)
            guard half>116*s else {continue}
            ratios.append(ratio)
            nest.size=ratio
            let center=Point(Float(screen.midX),Float(screen.minY)+28*s)
            nest.all();nest.toggle(.blue)
            let now=CACurrentMediaTime()
            for hz in [60,120,240] {
                left.reset(center-Point(half,0));right.reset(center+Point(half,0))
                nest.play(.right,for:.peach,at:now)
                nest.play(.left,for:.ink,at:now)
                for step in 0...hz*2 {
                    let t=now+Double(step)/Double(hz)
                    for runner in [left,right] {
                        runner.updateInteraction(t,1/Float(hz),.zero)
                        precondition(right.baseline.x-left.baseline.x>=s*170-0.002)
                        spacingChecks+=1
                    }
                }
                precondition(left.baseline.x>center.x-half && right.baseline.x<center.x+half)
                precondition(!left.controlled && !right.controlled)
            }
            nest.all()
            let edge=right.constrain(Point(Float(screen.maxX)-1,center.y))
            right.reset(edge)
            middle.reset(edge-Point(158*s,0))
            left.reset(right.baseline)
            let before=[middle.baseline,right.baseline]
            nest.greetNeighbor(of:left,now:now)
            precondition([middle.baseline,right.baseline]==before)
            precondition(simd_distance(left.baseline,right.baseline)>=150*s)
            precondition(simd_distance(left.baseline,middle.baseline)>=150*s)
            nest.toggle(.blue)
            left.reset(center-Point(half,0))
            nest.play(.right,for:.peach,at:now)
            precondition(left.controlled)
            left.updateInteraction(now+0.15,0.016,.zero)
            right.toss(Point(-140,240))
            let frozen=nest.pets.map{$0.baseline}
            nest.presentInStudio(true);nest.presentInStudio(false)
            precondition(nest.pets.map{$0.baseline}==frozen)
            precondition(!left.controlled && !right.controlled && left.animator.move == .idle && right.animator.move == .idle)
        }
        precondition(spacingChecks>0)
        nest.shutdown()
        let results:[String:Any]=["layout_after_group":true,"modes":rows,"frames":verified,"touch_checks":hits,"stars_caught":catches,
            "window_only_solo_actions":soloCount,"window_only_group_samples":stageCount,"switch_mid_relay":true,
            "hidden_panels_paused":true,"layout_after_demo":true,"hidden_desktop_stays_hidden":true,
            "opposing_run_checks":spacingChecks,"tested_scales":ratios,"edge_drop_clear":true,
            "movement_cancelled_during_demo":true,
            "relay_max_step_reference_px_at_120hz":maxStep,"simulated_input":true,"default_sound":"off",
            "display_rates":[60,90,120,144,165,240],"successful":true]
        try JSONSerialization.data(withJSONObject:results,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:"QA/interaction.json"))
        print("Interactive checks passed",verified,hits,catches,maxStep)
    }
}
