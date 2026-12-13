import Foundation
import Metal
import QuartzCore
import simd
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

struct Fiber {
    var root, offset, normal, pigment: F4
}
struct Mark {
    var xywh, color, aux: F4
    init(_ x: Float, _ y: Float, _ w: Float, _ h: Float, _ tint: Int,
         _ alpha: Float, _ shape: Int = 0, _ angle: Float = 0, z: Float = 200) {
        xywh = F4(x,y,w,h); color = F4(rgb(tint),alpha); aux = F4(Float(shape),angle,z,0)
    }
}
private struct FrameUniform {
    var origin, viewport, style: F4
}
private struct Bone {
    var m: Mat
    var n: simd_float3x3
    init(_ mat: Mat) {
        m = mat
        let b = simd_float3x3(columns: (mat.columns.0.xyz, mat.columns.1.xyz, mat.columns.2.xyz))
        n = b.inverse.transpose
    }
}
struct Artwork {
    var mesh = Mesh()
    var hairs = [Fiber]()
}
final class Model {
    let skin: MTLBuffer
    let triangles: MTLBuffer
    let fibers: MTLBuffer?
    let indexCount: Int
    let strandCount: Int
    let label: String
    init(_ art: Artwork, _ device: MTLDevice, _ name: String) {
        func put<T>(_ items:[T]) -> MTLBuffer {
            items.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)! }
        }
        skin = put(art.mesh.vertices)
        triangles = put(art.mesh.indices)
        indexCount = art.mesh.indices.count
        fibers = art.hairs.isEmpty ? nil : put(art.hairs)
        strandCount = art.hairs.count
        label = name
        skin.label = name + " · 形体"; triangles.label = name + " · 面"; fibers?.label = name + " · 绒毛"
    }
    var bytes: Int { skin.length+triangles.length+(fibers?.length ?? 0) }
}
// A slot becomes available only after the last GPU reader has finished.
// A hidden or throttled window cannot block the others or cause a stale overwrite.
private final class SpritePool: @unchecked Sendable {
    private var slots=[MTLBuffer]()
    private let lock=NSLock()
    func upload(_ grid:PixelGrid, to encoder:MTLRenderCommandEncoder, on command:MTLCommandBuffer) {
        let length=PixelGrid.size*PixelGrid.size*MemoryLayout<UInt32>.stride
        let b=lock.withLock { slots.popLast() } ?? command.device.makeBuffer(length:length,options:.storageModeShared)!
        grid.words.withUnsafeBytes { b.contents().copyMemory(from:$0.baseAddress!,byteCount:$0.count) }
        encoder.setFragmentBuffer(b,offset:0,index:0)
        command.addCompletedHandler { [weak self] _ in
            guard let self else{return}
            self.lock.withLock {if self.slots.count<18 {self.slots.append(b)}}
        }
    }
}
final class Target {
    var msaa: MTLTexture?
    var depth: MTLTexture?
    var width = 0
    var height = 0
    private var previousSamples=0
    func prepare(_ engine: Engine, color: MTLTexture, clear: MTLClearColor, samples:Int) -> MTLRenderPassDescriptor {
        if width != color.width || height != color.height || samples != previousSamples {
            previousSamples=samples
            width = color.width; height = color.height
            func attachment(_ format: MTLPixelFormat) -> MTLTexture {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:width,height:height,mipmapped:false)
                if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }
                d.usage = .renderTarget; d.storageMode = engine.device.hasUnifiedMemory ? .memoryless : .private
                return engine.device.makeTexture(descriptor:d)!
            }
            msaa = samples>1 ? attachment(.bgra8Unorm) : nil
            depth = attachment(.depth32Float)
        }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = msaa ?? color
        if samples > 1 { pass.colorAttachments[0].resolveTexture = color }
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = clear
        pass.colorAttachments[0].storeAction = samples>1 ? .multisampleResolve : .store
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        return pass
    }
}
struct Stage {
    var x: Float
    var y: Float
    var scale: Float
    var yaw: Float = 0
    var elevation: Float = 0
    var shadow = true
    var strandRatio: Float = 1
    var marks: [Mark] = []
    var edition: Edition = .toy
    var hitGrid: PixelGrid? = nil
}
enum ArtError: Error, CustomStringConvertible {
    case unavailable(String)
    var description:String { switch self { case let .unavailable(s): return s } }
}
let transparent = MTLClearColorMake(0,0,0,0)
final class Engine {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let samples: Int
    private let paint, hair, markings, pixel, garden, singleMarks, singlePixel, singleGarden: MTLRenderPipelineState
    private lazy var scenery:MTLTexture = {
        let tex=texture(Garden.width,Garden.height)
        let pixels=Garden()
        pixels.board.withUnsafeBytes { bytes in
            tex.replace(region:MTLRegionMake2D(0,0,Garden.width,Garden.height),mipmapLevel:0,
                        withBytes:bytes.baseAddress!,bytesPerRow:Garden.width*4)
        }
        return tex
    }()
    private let grid = PixelGrid()
    private let pool = SpritePool()
    private let solidDepth, markDepth: MTLDepthStencilState
    private(set) var models = [Friend:Model]()
    init(shader: URL, samples requested:Int = 4) throws {
        guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else {
            throw ArtError.unavailable("需要支持 Metal 的图形设备")
        }
        device = dev; queue = q
        let count = dev.supportsTextureSampleCount(requested) ? requested : 1
        samples = count
        let lib = try dev.makeLibrary(source:String(contentsOf:shader,encoding:.utf8), options:nil)
        func pipeline(_ name:String, blend:Bool = false, single:Bool=false) throws -> MTLRenderPipelineState {
            let p = MTLRenderPipelineDescriptor()
            p.label = name
            p.vertexFunction = lib.makeFunction(name:name+"Vertex")
            p.fragmentFunction = lib.makeFunction(name:name+"Fragment")
            p.rasterSampleCount = single ? 1:count
            p.depthAttachmentPixelFormat = .depth32Float
            let a = p.colorAttachments[0]!
            a.pixelFormat = .bgra8Unorm
            if blend {
                a.isBlendingEnabled = true
                a.sourceRGBBlendFactor = .one
                a.sourceAlphaBlendFactor = .one
                a.destinationRGBBlendFactor = .oneMinusSourceAlpha
                a.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try dev.makeRenderPipelineState(descriptor:p)
        }
        singleMarks=try pipeline("mark",blend:true,single:true)
        singlePixel=try pipeline("pixel",single:true)
        singleGarden=try pipeline("garden",single:true)
        garden = try pipeline("garden")
        pixel = try pipeline("pixel"); paint = try pipeline("model"); hair = try pipeline("hair"); markings = try pipeline("mark",blend:true)
        let d = MTLDepthStencilDescriptor()
        d.depthCompareFunction = .lessEqual; d.isDepthWriteEnabled = true
        solidDepth = dev.makeDepthStencilState(descriptor:d)!
        d.isDepthWriteEnabled = false
        markDepth = dev.makeDepthStencilState(descriptor:d)!
    }
    func load(_ id: Friend) {
        guard models[id] == nil else {return}
        let art: Artwork
        switch id {
        case .ink: art = Artwork(mesh:makeMoheng())
        case .peach,.blue: art = makePlush(id)
        }
        models[id] = Model(art,device,id.name)
    }
    func texture(_ w:Int, _ h:Int) -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
        d.storageMode = .shared
        d.usage = [.renderTarget,.shaderRead]
        return device.makeTexture(descriptor:d)!
    }
    private func draw(_ enc: MTLRenderCommandEncoder, command:MTLCommandBuffer, single:Bool, size: (Int,Int), id:Friend, pose p:Pose, stage:Stage) {
        var f = FrameUniform(origin: F4(stage.x,stage.y,stage.scale,p.time),
                             viewport:F4(2/Float(size.0),2/Float(size.1),p.power,p.blush),
                             style:F4(Float(id.rawValue),1/sqrtf(stage.strandRatio),0.23+abs(p.wiggle)*1.08+p.airborne*0.6,stage.edition == .pixel ? -1:1-p.blink))
        enc.setVertexBytes(&f,length:MemoryLayout<FrameUniform>.stride,index:2)
        enc.setFragmentBytes(&f,length:MemoryLayout<FrameUniform>.stride,index:2)
        func drawMarks(_ marks:[Mark]) {
            if marks.isEmpty {return}
            enc.setRenderPipelineState(single ? singleMarks:markings); enc.setDepthStencilState(markDepth)
            marks.withUnsafeBytes { raw in
                var offset = 0
                while offset < raw.count {
                    let n = min(raw.count-offset,MemoryLayout<Mark>.stride*80)
                    enc.setVertexBytes(raw.baseAddress! + offset,length:n,index:0)
                    enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6*n/MemoryLayout<Mark>.stride)
                    offset += n
                }
            }
        }
        if stage.shadow {
            let strength = 1/(1+max(p.jump,0)*0.067)
            let w: Float = id == .ink ? 94 : 78
            drawMarks([Mark(0,0,w,12,0x1a1d32,0.28*strength,0,0,z:-220),
                       Mark(0,0,w*0.7,5,0x171830,0.33*strength*strength,0,0,z:-219)])
        }
        if stage.edition == .pixel {
            let layer=stage.hitGrid ?? grid
            renderSprite(layer,id:id,pose:p,yaw:stage.yaw,elevation:stage.elevation)
            var motion=F4(p.sway,p.jump,cos(p.roll),sin(p.roll))
            enc.setRenderPipelineState(single ? singlePixel:pixel)
            enc.setDepthStencilState(solidDepth)
            enc.setVertexBytes(&motion,length:16,index:0)
            pool.upload(layer,to:enc,on:command)
            enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6)
            drawMarks(stage.marks)
            return
        }
        guard let mesh=models[id] else {return}
        let local = id == .ink ? poseMoheng(p) : posePlush(p,id)
        var root = T(V(p.sway,p.jump,0)) * pivot(V(0,78,0),RZ(p.roll))
        root = root * pivot(V(0,78,0),RX(stage.elevation)) * RY(p.spin+stage.yaw)
        let transforms = local.map { Bone(root * $0) }
        enc.setDepthStencilState(solidDepth)
        enc.setRenderPipelineState(paint)
        enc.setVertexBuffer(mesh.skin,offset:0,index:0)
        transforms.withUnsafeBytes { raw in
            if raw.count<=4096 {
                enc.setVertexBytes(raw.baseAddress!,length:raw.count,index:1)
            } else {
                enc.setVertexBuffer(device.makeBuffer(bytes:raw.baseAddress!, length:raw.count, options:.storageModeShared),offset:0,index:1)
            }
        }
        enc.drawIndexedPrimitives(type:.triangle,indexCount:mesh.indexCount,indexType:.uint32,indexBuffer:mesh.triangles,indexBufferOffset:0)
        if let hairs=mesh.fibers {
            enc.setRenderPipelineState(hair)
            enc.setVertexBuffer(hairs,offset:0,index:0)
            enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:Int(Float(mesh.strandCount)*stage.strandRatio)*3)
        }
        drawMarks(stage.marks)
    }
    @discardableResult
    func render(target:Target, to color:MTLTexture, clear:MTLClearColor = transparent,
                actors:[(Friend,Pose,Stage)],gardenTime:Float?=nil) -> MTLCommandBuffer {
        // Integer art needs no multisampled edges. The plush meshes keep 4x MSAA.
        let single = actors.allSatisfy{$0.2.edition == .pixel}
        let pass = target.prepare(self,color:color,clear:clear,samples:single ? 1:samples)
        let cb = queue.makeCommandBuffer()!
        let enc = cb.makeRenderCommandEncoder(descriptor:pass)!
        if var t=gardenTime {
            enc.setRenderPipelineState(single ? singleGarden:garden)
            enc.setDepthStencilState(markDepth)
            enc.setFragmentTexture(scenery,index:0)
            enc.setFragmentBytes(&t,length:4,index:0)
            enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        }
        for (id,p,s) in actors { draw(enc,command:cb,single:single,size:(color.width,color.height),id:id,pose:p,stage:s) }
        enc.endEncoding()
        return cb
    }
}
func imageFromTexture(_ tex:MTLTexture) -> CGImage {
    let rowBytes = tex.width*4
    var data = Data(count:rowBytes*tex.height)
    data.withUnsafeMutableBytes { buf in
        tex.getBytes(buf.baseAddress!, bytesPerRow:rowBytes,from:MTLRegionMake2D(0,0,tex.width,tex.height),mipmapLevel:0)
    }
    return CGImage(width:tex.width,height:tex.height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:rowBytes,
          space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little),
          provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
}
func writePNG(_ im:CGImage, _ path:String) throws {
    let url = URL(fileURLWithPath:path)
    guard let sink = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)
      else {throw ArtError.unavailable("无法写入 \(path)")}
    CGImageDestinationAddImage(sink,im,nil)
    if !CGImageDestinationFinalize(sink) {throw ArtError.unavailable("PNG 写入失败 \(path)")}
}
