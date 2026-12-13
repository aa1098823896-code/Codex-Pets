private func offlineGraph() throws -> ChimeOutput {
    let engine = AVAudioEngine()
    try engine.enableManualRenderingMode(.offline, format: ChimeScore.format, maximumFrameCount: 4096)
    precondition(engine.isInManualRenderingMode && engine.manualRenderingMode == .offline)
    let out = try ChimeOutput(engine: engine)
    precondition(out.engine.isInManualRenderingMode && out.engine.manualRenderingMode == .offline)
    return out
}

private struct Stats: Codable {
    let label: String
    let frames: Int
    let seconds: Double
    let absPeak: Float
    let rms: Double
    let largestStep: Float
    let maxDC: Double
    let buildMs: Double
}

private func check(_ notes: [ChimeScore.Note], _ label: String) -> Stats {
    let t = ProcessInfo.processInfo.systemUptime
    let clip = ChimeScore.render(notes)!
    let dt = ProcessInfo.processInfo.systemUptime - t
    let channels = clip.floatChannelData!
    let frames = Int(clip.frameLength)
    var peak: Float = 0, delta: Float = 0
    var sum = 0.0, dc = 0.0
    for c in 0...1 {
        let data = channels[c]
        var mean = 0.0
        precondition(data[0] == 0)
        precondition(data[frames-1] == 0)
        for i in 0..<frames {
            let x = data[i]
            precondition(x.isFinite && abs(x) <= 0.17001)
            peak = max(peak, abs(x))
            if i > 0 { delta = max(delta, abs(x - data[i - 1])) }
            sum += Double(x * x)
            mean += Double(x)
        }
        dc = max(dc, abs(mean) / Double(frames))
    }
    let rms = sqrt(sum / (Double(frames) * 2))
    precondition(peak > 0.010 && rms > 0.004 && rms < 0.08 && delta < 0.045 && dc < 0.0002)
    return Stats(label:label,frames:frames,seconds:Double(frames) / clip.format.sampleRate,
                 absPeak:peak,rms:rms,largestStep:delta,maxDC:dc,buildMs:dt*1000)
}

private func mixedOutput(_ graph: ChimeOutput, _ total: Int) throws -> Float {
    let engine = graph.engine
    precondition(engine.isInManualRenderingMode && engine.manualRenderingMode == .offline)
    let result = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 4096)!
    var totalRead = 0, failures = 0
    var peak: Float = 0
    while totalRead < total {
        let request = min(4096, total-totalRead)
        let status = try engine.renderOffline(AVAudioFrameCount(request), to: result)
        if status == .cannotDoInCurrentContext {
            failures += 1
            precondition(failures <= 10)
            continue
        }
        precondition(status == .success && result.frameLength == request)
        for c in 0...1 {
            for i in 0..<request {
                let x = result.floatChannelData![c][i]
                precondition(x.isFinite && abs(x) < 0.68)
                peak = max(peak, abs(x))
            }
        }
        totalRead += request
    }
    precondition(peak > 0.01)
    return peak
}

extension Chimes {
    fileprivate func audit() throws -> [String:Any] {
        precondition(enabled == false)
        for _ in 0..<300 { play(.blue,.touch); ensemble() }
        queue.sync { precondition(output == nil) }
        enabled = true
        let budgetStart = ProcessInfo.processInfo.systemUptime
        for _ in 0..<1000 { ensemble(); play(.blue,.jump); play(.ink,.finish); play(.peach,.sparkle) }
        let submitted = ProcessInfo.processInfo.systemUptime - budgetStart
        let measuredPeak = try queue.sync { () throws -> Float in
            guard let graph=output else {fatalError("no offline graph")}
            precondition(graph.players.filter(\.isPlaying).count == 4)
            return try mixedOutput(graph, 288000)
        }
        enabled = false
        queue.sync { precondition(output == nil) }
        enabled = true
        ensemble()
        stop()
        queue.sync { precondition(output == nil) }
        precondition(enabled)
        play(.blue, .touch)
        queue.sync { precondition(output != nil) }
        Thread.sleep(forTimeInterval: 1.32)
        queue.sync { precondition(output == nil) }
        enabled = false
        return ["manualOfflineOnly":true, "droppedExcessImpressions":true,
             "maxConcurrentVoices":4,"actualOfflineMixPeak":measuredPeak,
             "submitted4000RequestsMs":submitted*1000,"releasedOnStop":true,
             "releasedOnDisable":true,"releasedAfterIdle":true,"defaultSilent":true]
    }
}

@main private struct Audit {
    static func main() throws {
        var stats = [Stats]()
        for actor in Friend.allCases {
            for cue in ChimeCue.allCases {
                stats.append(check(ChimeScore.gesture(actor,cue), actor.slug + "." + String(describing:cue)))
            }
        }
        stats.append(check(ChimeScore.trio,"ensemble"))
        precondition(stats.count == 25 && stats.last!.frames == 288000)
        var data = try Chimes().audit()
        data["clips"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(stats))
        data["clipCount"] = stats.count
        data["trioNotes"] = ChimeScore.trio.count
        data["rateHz"] = ChimeScore.rate
        let result = try JSONSerialization.data(withJSONObject:data, options:[.sortedKeys,.prettyPrinted])
        try result.write(to: URL(fileURLWithPath:"Build/tone/metrics.json"))
        print("Output was manually rendered to RAM only.")
        print(String(decoding: result, as: UTF8.self))
    }
}
