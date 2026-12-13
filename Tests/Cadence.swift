import Foundation
import Metal
import QuartzCore
import simd
import Darwin

// A clocked workload only. No presentation layer and no claim of physical
// 120 Hz scan-out. Three independent render passes as in the desktop app.
@main enum Cadence {
    static func main() throws {
        let engine=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
        for id in Friend.allCases {engine.load(id)}
        let surfaces=Friend.allCases.map{_ in (Target(),engine.texture(414,432))}
        var ratio=mach_timebase_info_data_t()
        mach_timebase_info(&ratio)
        let ticks=Double(ratio.denom)/Double(ratio.numer)*1.0e9
        let hz=120
        let frames=12*hz
        var results=[String:Any]()
        let token=ProcessInfo.processInfo.beginActivity(options:[.userInitiatedAllowingIdleSystemSleep,.latencyCritical],reason:"三只宠物 · 高刷离屏验收")
        defer {ProcessInfo.processInfo.endActivity(token)}
        for skin in Edition.allCases {
            var latencies=[Double](),cost=[Double](),gpu=[Double]()
            var underruns=0
            func run(_ t:Float) throws ->Double {
                var commands=[MTLCommandBuffer]()
                for id in Friend.allCases {
                    let move:Move,local:Float
                    if t<1.17 {move = .idle;local=t}
                    else if t<4.52 {move = .charm;local=t-1.17}
                    else if t<6.0 {move = .flip;local=t-4.52}
                    else {move = .ensemble;local=t-6.0}
                    let a=t*4+Float(id.rawValue)*1.23
                    let gaze:Point=move == .idle ? Point(sin(a),cos(a)):.zero
                    let p=Motion.sample(id,move,local,clock:t,gaze:gaze)
                    let st=Stage(x:207,y:391,scale:1.64,strandRatio:0.7052,marks:Effects.sample(id,move,local,p),edition:skin)
                    let out=surfaces[id.rawValue]
                    let buffer=engine.render(target:out.0,to:out.1,actors:[(id,p,st)])
                    commands.append(buffer)
                    buffer.commit()
                }
                commands.last!.waitUntilCompleted()
                var duration:Double=0
                for buffer in commands {
                    if let e=buffer.error {throw e}
                    duration+=(buffer.gpuEndTime-buffer.gpuStartTime)*1000
                }
                return duration
            }
            for i in 0..<90 {_=try autoreleasepool{try run(Float(i)/120)}}
            let start=mach_absolute_time()+UInt64(ticks*0.1)
            for index in 0..<frames {
                let scheduled=start+UInt64(ticks*Double(index)/Double(hz))
                mach_wait_until(scheduled)
                let begin=mach_absolute_time()
                let g=try autoreleasepool {try run(Float(index)/120)}
                let finish=mach_absolute_time()
                let elapsed=(Double(finish)-Double(scheduled))*1000/ticks
                if elapsed>1000/Double(hz) {underruns+=1}
                latencies.append(elapsed)
                cost.append(Double(finish-begin)*1000/ticks)
                gpu.append(g)
            }
            let delta=Double(mach_absolute_time()-start)/ticks
            func summarize(_ a:[Double])->[String:Double] {
                let b=a.sorted()
                return ["median":b[b.count/2],"p95":b[b.count*95/100],"p99":b[b.count*99/100],"max":b.last!]
            }
            let data:[String:Any]=["timed_batches":frames,"independent_panels":3,"elapsed_s":delta,
                "batches_over_8_33_ms":underruns,"batch_wall_ms":summarize(cost),
                "scheduled_to_finished_ms":summarize(latencies),"total_gpu_ms":summarize(gpu)]
            results[skin.rawValue]=data
            print(skin,"over budget",underruns,"of",frames,summarize(latencies))
        }
        results["physical_display"]=false
        results["target_hz"]=hz
        results["device"]=engine.device.name
        results["method"]="mach_wait_until at 120 samples/s; each tick renders 3 independent panels, waits for GPU completion. No display/compositor."
        try JSONSerialization.data(withJSONObject:results,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:"QA/cadence.json"))
    }
}
