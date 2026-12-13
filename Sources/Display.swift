import AppKit
import Metal
import QuartzCore

struct LiveFrame {
    var actor:Friend
    var pose:Pose
    var stage:Stage
    var others:[(Friend,Pose,Stage)]=[]
    var gardenTime:Float?=nil
    var actors:[(Friend,Pose,Stage)] {
        if others.isEmpty {return [(actor,pose,stage)]}
        return [(actor,pose,stage)] + others
    }
}
struct RefreshStats {
    var expected = 0
    var callbacks=[Double]()
    var presents=[Double]()
    var gpu=[Double]()
    var skipped = 0
    var errors = 0
    var started:Double=0
    var active=false
    mutating func begin(_ hz:Int) {
        self=RefreshStats()
        expected=hz;started=CACurrentMediaTime();active=true
    }
    func summary()->[String:Any] {
        func percentile(_ a:[Double],_ f:Double)->Double {
            guard !a.isEmpty else { return 0 }
            return a.sorted()[min(a.count-1,Int(Double(a.count-1)*f))]
        }
        func rate(_ ticks:[Double])->Double {
            guard let first=ticks.first,let last=ticks.last, last>first else {return 0}
            return Double(ticks.count-1)/(last-first)
        }
        let stamps=presents.filter{$0>0}.sorted()
        let gaps=zip(stamps.dropFirst(),stamps).map{ ($0-$1)*1000 }
        let nominal=1000/Double(max(1,expected))
        return ["screen_hz":expected,"callbacks":callbacks.count,"callback_rate":rate(callbacks),
                "presented":stamps.count,"presented_fps":rate(stamps),
                "p50_gap_ms":percentile(gaps,0.50),"p95_gap_ms":percentile(gaps,0.95),
                "p99_gap_ms":percentile(gaps,0.99),"long_gaps":gaps.filter{$0>nominal*1.50}.count,
                "gpu_ms_p50":percentile(gpu,0.5),"gpu_ms_p95":percentile(gpu,0.95),
                "draw_skips":skipped,"gpu_errors":errors]
    }
}

@MainActor
final class LiveView:NSView {
    let engine:Engine
    let surface: CAMetalLayer
    private let canvas = Target()
    private var sync:CADisplayLink?
    private var screenToken:NSObjectProtocol?
    private var lastSample:Double=0
    private var frameCount=0
    var fps=0
    var maximum=60
    var stats=RefreshStats()
    var onFrame:((Double,CGSize,CGFloat)->LiveFrame?)?
    var onPress:((NSEvent)->Void)?
    var onMove:((NSEvent)->Void)?
    var onRelease:((NSEvent)->Void)?
    var onMenu:((NSEvent)->Void)?
    var onScroll:((NSEvent)->Void)?
    var onZoom:((NSEvent)->Void)?
    var onRate:((Int,Int)->Void)?
    var enabled=true {didSet{sync?.isPaused = !enabled}}
    init(engine:Engine,frame:NSRect) {
        self.engine=engine
        let metal=CAMetalLayer()
        metal.device=engine.device
        metal.pixelFormat = .bgra8Unorm
        metal.colorspace=CGColorSpace(name:CGColorSpace.sRGB)
        metal.isOpaque=false
        metal.framebufferOnly=true
        metal.displaySyncEnabled=true
        metal.maximumDrawableCount=3
        metal.presentsWithTransaction=false
        metal.allowsNextDrawableTimeout=true
        metal.backgroundColor = NSColor.clear.cgColor
        surface=metal
        super.init(frame:frame)
        layer=metal;wantsLayer=true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("宠物，可轻点、拖动或右键展开菜单")
    }
    required init?(coder:NSCoder) {fatalError()}
    override var isOpaque:Bool{false}
    override var mouseDownCanMoveWindow:Bool{false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
    override func mouseDown(with event:NSEvent){onPress?(event)}
    override func mouseDragged(with event:NSEvent){onMove?(event)}
    override func mouseUp(with event:NSEvent){onRelease?(event)}
    override func rightMouseDown(with event:NSEvent){onMenu?(event)}
    override func scrollWheel(with event:NSEvent){onScroll?(event)}
    override func magnify(with event:NSEvent){onZoom?(event)}
    func detach() {
        if let old=screenToken {NotificationCenter.default.removeObserver(old);screenToken=nil}
        sync?.invalidate();sync=nil
    }
    override func viewDidMoveToWindow(){
        super.viewDidMoveToWindow()
        detach()
        guard let w=window else{return}
        let d=displayLink(target:self,selector:#selector(tick(_:)))
        sync=d
        screenToken=NotificationCenter.default.addObserver(forName:NSWindow.didChangeScreenNotification,object:w,queue:.main) { [weak self] _ in
            MainActor.assumeIsolated {self?.tune()}
        }
        tune()
        d.isPaused = !enabled
        d.add(to:.main,forMode:.common)
    }
    override func viewDidChangeBackingProperties(){ super.viewDidChangeBackingProperties();tune() }
    func tune() {
        let screen=window?.screen ?? NSScreen.main
        let newMaximum=max(1,screen?.maximumFramesPerSecond ?? 60)
        if maximum != newMaximum {lastSample=0;frameCount=0;maximum=newMaximum}
        let hz=Float(maximum)
        sync?.preferredFrameRateRange=CAFrameRateRange(minimum:hz,maximum:hz,preferred:hz)
        let dpi=window?.backingScaleFactor ?? 2
        CATransaction.begin();CATransaction.setDisableActions(true)
        surface.contentsScale=dpi
        surface.drawableSize=CGSize(width:max(1,(bounds.width*dpi).rounded()),height:max(1,(bounds.height*dpi).rounded()))
        CATransaction.commit()
    }
    override func setFrameSize(_ newSize:NSSize) {super.setFrameSize(newSize);if window != nil {tune()}}
    @objc private func tick(_ sender:CADisplayLink) {
        guard enabled,window?.isVisible == true,bounds.width>1,bounds.height>1 else{return}
        let now=sender.targetTimestamp
        let size=surface.drawableSize
        let scale=surface.contentsScale
        if stats.active {stats.callbacks.append(sender.timestamp)}
        guard let next=onFrame?(now,size,scale),let drawable=surface.nextDrawable() else {if stats.active{stats.skipped+=1};return}
        let command=engine.render(target:canvas,to:drawable.texture,actors:next.actors,gardenTime:next.gardenTime)
        let capture=stats.active
        if capture || onRate != nil {
            drawable.addPresentedHandler { [weak self] shown in
                let stamp=shown.presentedTime
                DispatchQueue.main.async { [weak self] in
                    guard let v=self,stamp>0 else {return}
                    if capture && v.stats.active {v.stats.presents.append(stamp)}
                    if v.onRate != nil {
                        if v.lastSample==0 || stamp-v.lastSample>1.75 {v.frameCount=0;v.lastSample=stamp}
                        else {v.frameCount+=1}
                        if stamp-v.lastSample>=1 {
                            v.fps=Int((Double(v.frameCount)/(stamp-v.lastSample)).rounded())
                            v.onRate?(v.fps,v.maximum);v.frameCount=0;v.lastSample=stamp
                        }
                    }
                }
            }
        }
        if capture {
            command.addCompletedHandler{[weak self] result in
                let duration=(result.gpuEndTime-result.gpuStartTime)*1000
                let failed=result.status == .error
                DispatchQueue.main.async{ [weak self] in
                    guard let v=self,v.stats.active else{return}
                    if failed {v.stats.errors+=1} else {v.stats.gpu.append(duration)}
                }
            }
        }
        command.present(drawable);command.commit()
    }
}
