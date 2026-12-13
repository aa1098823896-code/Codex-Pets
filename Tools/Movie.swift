import Foundation
import AVFoundation
import CoreVideo
import Metal

// Render directly into the encoder's IOSurface-backed pixel pool. The movie
// uses the same calibrated pose sampler, prop trajectories and sound synth as the app.
private struct Clip {
    let act:Act
    let style:Edition
    let count:Int
    init(_ a:Act,_ s:Edition,_ n:Int){act=a;style=s;count=n}
}
@main struct Movie {
    private static let program=[Clip(.touch,.pixel,90),Clip(.charm,.pixel,204),
        Clip(.relay,.pixel,536),Clip(.journey,.toy,222),Clip(.feed,.toy,180),
        Clip(.ensemble,.pixel,360),Clip(.touch,.pixel,58)]
    private static let w=1536,h=864
    private static let frequency:Int32=60
    private static let frameCount=program.reduce(0){$0+$1.count}
    private static let length=CMTime(value:CMTimeValue(frameCount),timescale:frequency)
    private static let silent=URL(fileURLWithPath:"Build/scene.mp4")
    private static let music=URL(fileURLWithPath:"Build/score.m4a")
    private static let result=URL(fileURLWithPath:"QA/三小只演示.mp4")
    private static func musicalScore() throws {
        var track=[ChimeScore.Note]()
        var base=0.0
        func add(_ notes:[ChimeScore.Note],_ dt:Double,level:Double=1) {
            for n in notes {track.append(.init(actor:n.actor,at:base+dt+n.at,key:n.key,length:n.length,gain:n.gain*level,bend:n.bend))}
        }
        func call(_ a:Friend,_ cue:ChimeCue,_ dt:Double){add(ChimeScore.gesture(a,cue),dt)}
        func note(_ t:Double,_ who:Friend,_ key:Double,_ duration:Double,_ gain:Double) {
            track.append(.init(actor:who,at:base+t,key:key,length:duration,gain:gain,bend:0))
        }
        for (index,c) in program.enumerated() {
            switch c.act {
            case .touch:
                if index==0 {
                    note(0,.ink,50,1.2,0.57);note(0.25,.blue,69,0.95,0.49)
                    note(0.5,.peach,74,1.1,0.78);note(1.0,.peach,78,0.72,0.67)
                } else {
                    note(0,.blue,81,0.83,0.38);note(0,.ink,50,0.84,0.52)
                }
            case .charm:
                for j in 0..<7 {
                    note(Double(j)*0.46,.blue,[66,69,71,69,66,73,74][j],0.62,0.48)
                }
                note(0,.ink,55,1,0.71);note(0.92,.ink,59,0.94,0.52);note(1.84,.ink,50,1.2,0.64)
                call(.peach,.sparkle,1.32);call(.ink,.sparkle,2.25)
            case .relay:
                for j in 0..<4 {
                    let dt=Double(j)*RelayBeat.segment
                    let a=RelayBeat.route[j],b=RelayBeat.route[j+1]
                    let root:Double=[50,47,43,45][j]
                    note(dt,.ink,root,0.81,0.6);note(dt+0.78,.ink,root+7,0.75,0.52)
                    call(a,.toss,dt+0.36);call(b,.touch,dt+1.21)
                    note(dt+0.64,.blue,root+24,0.40,0.42)
                    note(dt+0.85,.peach,root+31,0.39,0.47)
                }
                call(.peach,.finish,6.32)
                for j in 0..<8 {note(6.24+Double(j)*0.265,j%2==0 ? .blue:.ink,[62,69,74,78,81,78,76,74][j],0.64,0.65)}
            case .journey:
                for j in 0..<14 {note(Double(j)*0.25,.blue,[66,69,71,74,78,81,78,74,76,73,69,66,64,62][j],0.53,j%4==0 ? 0.72:0.39)}
                for j in 0..<4 {note(Double(j)*0.9,.ink,[47,43,50,45][j],0.87,0.78)}
            case .feed:
                call(.peach,.eat,0.7);call(.blue,.eat,1.07);call(.ink,.eat,1.47)
                note(0,.ink,50,1.01,0.57);note(0.25,.peach,69,0.68,0.56)
                note(1.85,.ink,45,0.9,0.73);note(2.0,.blue,69,0.8,0.51);note(2.5,.peach,73,0.71,0.62)
            case .ensemble:add(ChimeScore.trio,0)
            case .rain:break
            }
            base+=Double(c.count)/Double(frequency)
        }
        guard let pcm=ChimeScore.render(track),let channels=pcm.floatChannelData else {throw ArtError.unavailable("配乐渲染失败")}
        for j in 0...1 {for k in 0..<Int(pcm.frameLength) {channels[j][k]*=2.38}}
        let fmt:[String:Any]=[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:Double(ChimeScore.rate),
            AVNumberOfChannelsKey:2,AVEncoderBitRateKey:192000]
        let a=try AVAudioFile(forWriting:music,settings:fmt,commonFormat:.pcmFormatFloat32,interleaved:false)
        try a.write(from:pcm)
    }
    private static func render() throws {
        let e=try Engine(shader:URL(fileURLWithPath:"Sources/Render.metal"))
        for id in Friend.allCases {e.load(id)}
        let canvas=Target(),size=CGSize(width:w,height:h)
        var cache:CVMetalTextureCache?
        precondition(CVMetalTextureCacheCreate(nil,nil,e.device,nil,&cache)==kCVReturnSuccess)
        let writer=try AVAssetWriter(outputURL:silent,fileType:.mp4)
        let compression:[String:Any]=[AVVideoAverageBitRateKey:12_000_000,
            AVVideoMaxKeyFrameIntervalKey:60,AVVideoExpectedSourceFrameRateKey:60,
            AVVideoAllowFrameReorderingKey:false,AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel]
        let settings:[String:Any]=[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:w,AVVideoHeightKey:h,
            AVVideoCompressionPropertiesKey:compression,AVVideoColorPropertiesKey:[
                AVVideoColorPrimariesKey:AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey:AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey:AVVideoYCbCrMatrix_ITU_R_709_2]]
        let video=AVAssetWriterInput(mediaType:.video,outputSettings:settings)
        let attrib:[String:Any]=[kCVPixelBufferWidthKey as String:w,kCVPixelBufferHeightKey as String:h,
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String:[:],kCVPixelBufferMetalCompatibilityKey as String:true]
        let adaptor=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:video,sourcePixelBufferAttributes:attrib)
        writer.add(video)
        guard writer.startWriting() else {throw writer.error ?? ArtError.unavailable("无法启动硬件编码")}
        writer.startSession(atSourceTime:.zero)
        var i=0
        for clip in program {
            for step in 0..<clip.count {
                try autoreleasepool {
                    while !video.isReadyForMoreMediaData && writer.status == .writing {
                        Thread.sleep(forTimeInterval:0.002)
                    }
                    guard writer.status == .writing,let pool=adaptor.pixelBufferPool else {throw writer.error ?? ArtError.unavailable("视频写入失败")}
                    var block:CVPixelBuffer?
                    guard CVPixelBufferPoolCreatePixelBuffer(nil,pool,&block)==kCVReturnSuccess,let block else {throw ArtError.unavailable("编码缓冲分配失败")}
                    var view:CVMetalTexture?
                    let attrs=[kCVMetalTextureUsage as String:MTLTextureUsage.renderTarget.rawValue] as CFDictionary
                    guard CVMetalTextureCacheCreateTextureFromImage(nil,cache!,block,attrs,.bgra8Unorm,w,h,0,&view)==kCVReturnSuccess,
                          let view,let tex=CVMetalTextureGetTexture(view) else {throw ArtError.unavailable("视频纹理映射失败")}
                    let t=Double(step)/60,clock=Float(i)/60
                    let team=Bay.team(size,style:clip.style,act:clip.act,time:t,clock:clock)
                    let b=e.render(target:canvas,to:tex,actors:team,gardenTime:clock)
                    b.commit();b.waitUntilCompleted()
                    if let err=b.error {throw err}
                    let pts=CMTime(value:CMTimeValue(i),timescale:frequency)
                    guard adaptor.append(block,withPresentationTime:pts) else {throw writer.error ?? ArtError.unavailable("提交视频帧失败")}
                    i+=1
                }
            }
            print("渲染进度",i,frameCount);fflush(stdout)
        }
        writer.endSession(atSourceTime:length)
        video.markAsFinished()
        let done=DispatchSemaphore(value:0)
        writer.finishWriting{done.signal()};done.wait()
        guard writer.status == .completed else {throw writer.error ?? ArtError.unavailable("视频封装失败")}
    }
    private static func combine() async throws {
        let mix=AVMutableComposition()
        for (kind,url) in [(AVMediaType.video,silent),(AVMediaType.audio,music)] {
            let asset=AVURLAsset(url:url)
            let tracks=try await asset.loadTracks(withMediaType:kind)
            guard let track=tracks.first,let output=mix.addMutableTrack(withMediaType:kind,preferredTrackID:kCMPersistentTrackID_Invalid) else {throw ArtError.unavailable("音视频轨道无效")}
            let span=try await asset.load(.duration)
            try output.insertTimeRange(CMTimeRange(start:.zero,duration:min(span,length)),of:track,at:.zero)
        }
        guard let export=AVAssetExportSession(asset:mix,presetName:AVAssetExportPresetPassthrough) else {throw ArtError.unavailable("导出会话失败")}
        export.shouldOptimizeForNetworkUse=true
        if #available(macOS 15,*) {try await export.export(to:result,as:.mp4)}
        else {
            export.outputURL=result;export.outputFileType = .mp4
            await export.export()
            if let e=export.error {throw e}
        }
    }
    private static func validate() async throws {
        let asset=AVURLAsset(url:result)
        let tracks=try await asset.loadTracks(withMediaType:.video)
        let sound=try await asset.loadTracks(withMediaType:.audio)
        let sizes=try await tracks[0].load(.naturalSize)
        let fps=try await tracks[0].load(.nominalFrameRate)
        let duration=try await asset.load(.duration)
        let r=try AVAssetReader(asset:asset)
        let stream=AVAssetReaderTrackOutput(track:tracks[0],outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
        stream.alwaysCopiesSampleData=false
        r.add(stream)
        precondition(r.startReading())
        var count=0
        while let packet=stream.copyNextSampleBuffer() {
            // Container boundary packets are not displayed video frames.
            guard CMSampleBufferGetImageBuffer(packet) != nil else {continue}
            let delta=abs(CMSampleBufferGetPresentationTimeStamp(packet).seconds-Double(count)/60)
            precondition(delta<0.0001);count+=1
        }
        precondition(count==frameCount && fps>59.98 && sound.count==1 && r.status == .completed)
        let report:[String:Any]=["duration":duration.seconds,"height":sizes.height,"width":sizes.width,"fps":fps,
                                  "audioTracks":sound.count,"videoSamples":count,"timestampsVerified":true]
        try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:"QA/movie.json"))
        print(report)
    }
    static func main() async throws {
        if CommandLine.arguments.contains("--check") {try await validate();return}
        let fm=FileManager.default
        if !CommandLine.arguments.contains("--mux") {
            for temp in [silent,music] where fm.fileExists(atPath:temp.path) {try fm.removeItem(at:temp)}
            try musicalScore()
            try render()
        }
        if fm.fileExists(atPath:result.path) {try fm.removeItem(at:result)}
        try await combine()
        try await validate()
    }
}
