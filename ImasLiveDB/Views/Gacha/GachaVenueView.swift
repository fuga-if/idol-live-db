import MetalKit
import SwiftUI

/// 会場の絵 1 枚分の描き方。
struct GachaVenueLayer {
    enum Source { case clip, still }
    let source: Source
    let light: GachaLight
    /// 画面の中の、絵を置く四角 (pt)。
    let rect: CGRect
    var opacity: Double = 1
}

/// 会場の動画を読み、コアの決めた色を掛けて描く。
///
/// 動画には色が無く、光の層だけが入っている (詰め方は design/gacha3d/v2/pack.py)。
/// 絵の式は design/gacha3d/v2/grade.py の `tonemap` / `pillar_tint` と同じ。
@MainActor
final class GachaVenueRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let commands: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private var cache: CVMetalTextureCache?
    private let empty: MTLTexture

    private let infos = Dictionary(uniqueKeysWithValues: gachaClipInfos().map { ($0.clip, $0) })
    private var readers: [GachaClip: GachaClipReader] = [:]
    private var lastFrame: GachaClipReader.Frame?
    private var stills: [CVPixelBuffer] = []
    private let pillars: Int

    /// 描くたびに呼ぶ。奥から順。
    var layers: () -> [GachaVenueLayer] = { [] }

    init?(pillars: Int) {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue(),
              let lib = try? d.makeLibrary(source: GachaVenueShader.source, options: nil) else { return nil }
        let p = MTLRenderPipelineDescriptor()
        p.vertexFunction = lib.makeFunction(name: "venueVertex")
        p.fragmentFunction = lib.makeFunction(name: "venueFragment")
        let c = p.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm
        c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .sourceAlpha
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Unorm, width: 1, height: 1, mipmapped: false)
        guard let state = try? d.makeRenderPipelineState(descriptor: p), let e = d.makeTexture(descriptor: t) else { return nil }
        var zero: UInt16 = 0
        e.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &zero, bytesPerRow: 2)
        device = d
        commands = q
        pipeline = state
        empty = e
        self.pillars = pillars
        super.init()
        CVMetalTextureCacheCreate(nil, nil, d, nil, &cache)
    }

    /// 先に読み始める。描く直前に始めると頭のコマが遅れるので、1 つ前の場面のうちに呼ぶ。
    func prepare(_ clip: GachaClip, hasPillars: Bool = true) {
        guard readers[clip] == nil, let info = infos[clip] else { return }
        readers[clip] = GachaClipReader(info: info, pillars: hasPillars ? pillars : 0, loops: clip == .wait)
    }

    /// 最初のコマを描けるか。
    func isReady(_ clip: GachaClip) -> Bool { readers[clip]?.isReady ?? true }

    func prepareStills() async {
        if stills.isEmpty { stills = await GachaClipReader.stills("still") }
    }

    func release(_ clips: [GachaClip]) {
        for c in clips { readers.removeValue(forKey: c)?.stop() }
    }

    func stop() {
        release(Array(readers.keys))
        lastFrame = nil
        layers = { [] }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let pass = view.currentRenderPassDescriptor, let buffer = commands.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        var keep: [CVMetalTexture] = []
        let size = view.bounds.size
        for layer in layers() where layer.opacity > 0 && size.width > 0 {
            var images: [CVPixelBuffer?]
            switch layer.source {
            case .clip:
                if let f = readers[layer.light.clip]?.frame(Int(layer.light.frame)) { lastFrame = f }
                guard let f = lastFrame else { continue }
                images = [f.a, f.b, f.pillar, nil]
            case .still:
                guard stills.count == 4 else { continue }
                images = stills
            }
            var slot = 0
            for image in images {
                for plane in 0..<2 {
                    let t = image.flatMap { texture($0, plane: plane) }
                    if let t { keep.append(t) }
                    encoder.setFragmentTexture(t.flatMap(CVMetalTextureGetTexture) ?? empty, index: slot)
                    slot += 1
                }
            }
            let r = layer.rect
            var quad = SIMD4<Float>(Float(r.minX / size.width) * 2 - 1, 1 - Float(r.minY / size.height) * 2,
                                    Float(r.maxX / size.width) * 2 - 1, 1 - Float(r.maxY / size.height) * 2)
            var mode = SIMD2<Float>(layer.source == .still ? 1 : 0, Float(layer.opacity))
            encoder.setVertexBytes(&quad, length: MemoryLayout.size(ofValue: quad), index: 0)
            encoder.setFragmentBytes(layer.light.uniforms, length: layer.light.uniforms.count * 4, index: 0)
            encoder.setFragmentBytes(&mode, length: MemoryLayout.size(ofValue: mode), index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        encoder.endEncoding()
        if let d = view.currentDrawable { buffer.present(d) }
        // 描き終わるまでテクスチャを持っておく。
        let held = Held(list: keep)
        buffer.addCompletedHandler { _ in _ = held }
        buffer.commit()
    }

    private struct Held: @unchecked Sendable { let list: [CVMetalTexture] }

    private func texture(_ image: CVPixelBuffer, plane: Int) -> CVMetalTexture? {
        guard let cache else { return nil }
        var out: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(nil, cache, image, nil, plane == 0 ? .r8Unorm : .rg8Unorm,
                                                  CVPixelBufferGetWidthOfPlane(image, plane),
                                                  CVPixelBufferGetHeightOfPlane(image, plane), plane, &out)
        return out
    }
}

struct GachaVenueView: UIViewRepresentable {
    let renderer: GachaVenueRenderer

    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: renderer.device)
        v.colorPixelFormat = .bgra8Unorm
        // まだ何も描けないコマと、絵の外は舞台の地の色。
        let bg = QS.bg.resolve(in: EnvironmentValues())
        v.clearColor = MTLClearColorMake(Double(bg.red), Double(bg.green), Double(bg.blue), 1)
        v.preferredFramesPerSecond = 60
        v.isUserInteractionEnabled = false
        v.delegate = renderer
        return v
    }

    func updateUIView(_ view: MTKView, context: Context) {}

    static func dismantleUIView(_ view: MTKView, coordinator: ()) {
        view.isPaused = true
        view.delegate = nil
    }
}

/// シェーダ。ビルド環境に Metal の道具が要らないよう、起動時に組む。
/// Android の `GachaVenueShader` と同じ式 (直すときは両方)。
enum GachaVenueShader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    // uniforms (コアの GachaLight.uniforms):
    //  0 ペンライトの色・虹の強さ   1 照明の色・虹の強さ   2 舞台の色・柱の強さ   3 モニターの色・柱の先の高さ
    //  4 地・揺れ・粒の種          5 プチュン (有無・線の太さ・線の長さ・濃さ)
    //  6-15 柱の色と種類 (0 単色 1 SSR 2 UR)   16 柱の位置の係数   17 柱の本数
    struct V { float4 pos [[position]]; float2 uv; };

    vertex V venueVertex(uint i [[vertex_id]], constant float4 &q [[buffer(0)]]) {
        float2 uv = float2(i & 1, i >> 1);
        V o;
        o.pos = float4(mix(q.x, q.z, uv.x), mix(q.y, q.w, uv.y), 0, 1);
        o.uv = uv;
        return o;
    }

    constexpr sampler S(filter::linear, address::clamp_to_edge);
    static float raw(float v) { return (v * 255.0 - 16.0) / 219.0; }
    static float light(float v) { return max((exp2(raw(v) * 8.174925683) - 1.0) / 24.0, 0.0); }

    constant float3 RB[7] = {
        float3(1.1804, 0.0232, 0.1494), float3(1.1385, 0.2928, 0.0), float3(1.0673, 0.7207, 0.0), float3(0.0, 0.7517, 0.0197),
        float3(0.0, 0.4929, 1.1444), float3(0.2169, 0.0851, 1.2021), float3(1.0247, 0.0953, 0.7547) };

    static float3 tonemap(float3 c) {
        c = max(c, 0.0);
        float peak = max(c.r, max(c.g, c.b));
        float t = 1.0 - exp(-1.30 * pow(peak, 1.32));
        float wash = pow(clamp((peak - 1.6) / 9.0, 0.0, 1.0), 0.85) * 0.85;
        float3 o = t * (c / max(peak, 1e-6) * (1.0 - wash) + wash) + float3(0.0030, 0.0025, 0.0048) * (1.0 - t);
        return clamp(select(1.055 * pow(max(o, 1e-9), 1.0 / 2.4) - 0.055, o * 12.92, o <= 0.0031308), 0.0, 1.0);
    }

    static void pillar(constant float4 *u, int i, float y, thread float3 &col, thread float3 &core) {
        float4 p = u[6 + i];
        if (p.w < 0.5) { col = p.rgb; core = p.rgb * 0.8 + 0.12; return; }
        float q = fmod(y * 9.0 + float(i) * 1.7, 7.0);
        int a = int(q);
        col = mix(RB[a % 7], RB[(a + 1) % 7], smoothstep(0.0, 1.0, q - float(a))) * 1.35;
        core = p.w > 1.5 ? float3(5.0, 2.4, 0.375) : col * 0.7 + 0.35;
    }

    fragment float4 venueFragment(V in [[stage_in]], constant float4 *u [[buffer(0)]], constant float2 &mode [[buffer(1)]],
                                  texture2d<float> aY [[texture(0)]], texture2d<float> aC [[texture(1)]],
                                  texture2d<float> bY [[texture(2)]], texture2d<float> bC [[texture(3)]],
                                  texture2d<float> cY [[texture(4)]], texture2d<float> cC [[texture(5)]],
                                  texture2d<float> dY [[texture(6)]], texture2d<float> dC [[texture(7)]]) {
        float2 uv = in.uv;
        float3 acc;
        if (u[5].x > 0.5) {
            float y = abs(uv.y - 0.44), x = abs(uv.x - 0.5);
            float l = exp(-pow(y / u[5].y, 2.0)) * 6.0 + exp(-y / 0.012) * 0.35;
            acc = l * clamp((u[5].z - x) / 0.02, 0.0, 1.0) * u[5].w * float3(0.9216, 0.8796, 0.7991);
        } else {
            float pen = light(aY.sample(S, uv).r);
            float2 bs = aC.sample(S, uv).rg;
            float beam = light(bs.r), screen = light(bs.g), mon = 0.0;
            if (mode.x > 0.5) {
                mon = light(cY.sample(S, uv).r);
                float2 p = cC.sample(S, uv).rg, b = dC.sample(S, uv).rg;
                float s = sin(u[4].y * 6.2831853), c = cos(u[4].y * 6.2831853);
                pen *= 1.0 + 0.38 * (s * (raw(p.r) * 2.0 - 1.0) + c * (raw(p.g) * 2.0 - 1.0));
                beam *= 1.0 + 0.42 * (s * (raw(b.r) * 2.0 - 1.0) + c * (raw(b.g) * 2.0 - 1.0));
            }
            float2 h = bC.sample(S, uv).rg;
            float r = raw(h.r), b = raw(h.g);
            float sum = clamp(0.67327023 + 4.14757633 * r + 4.14345884 * b - 3.92670178 * r * r - 3.95890522 * b * b - 4.09508801 * r * b, 0.7, 1.95);
            float3 hue = max(float3(r, 1.0 - r - b, b), 0.0) * sum;
            acc = light(bY.sample(S, uv).r) * float3(0.850, 0.639, 1.503) * u[4].x
                + pen * u[0].rgb + beam * u[1].rgb + screen * u[2].rgb + mon * u[3].rgb
                + hue * (pen * u[0].w + beam * u[1].w);
            if (u[2].w > 0.0 && mode.x < 0.5) {
                float up = clamp((uv.y - u[3].w) / 0.10, 0.0, 1.0);
                if (up > 0.0) {
                    float X = uv.x * 2.0 - 1.0, n = u[17].x;
                    float f = clamp((X * u[16].z - u[16].x) / (u[16].y - X * u[16].w), 0.0, n - 1.0);
                    int i = int(clamp(floor(f), 0.0, max(n - 2.0, 0.0)));
                    float3 c0, k0, c1, k1;
                    pillar(u, i, uv.y, c0, k0);
                    pillar(u, min(i + 1, int(n) - 1), uv.y, c1, k1);
                    float w = smoothstep(0.0, 1.0, (f - float(i) - 0.36) / 0.28);
                    acc += (light(cY.sample(S, uv).r) * mix(c0, c1, w) + light(cC.sample(S, uv).r) * mix(k0, k1, w)) * up * u[2].w;
                }
            }
        }
        float3 o = tonemap(acc);
        // 段差を隠す細かい粒
        float g = fract(sin(dot(floor(in.pos.xy) + u[4].z * 7.0, float2(12.9898, 78.233))) * 43758.5453) - 0.5;
        o += g * 0.019 * (1.0 - (o.r + o.g + o.b) / 3.0);
        return float4(o, mode.y);
    }
    """
}
