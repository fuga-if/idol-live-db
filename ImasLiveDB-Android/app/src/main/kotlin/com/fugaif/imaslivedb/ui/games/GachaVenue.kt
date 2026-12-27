package com.fugaif.imaslivedb.ui.games

import android.content.Context
import android.opengl.GLES30
import android.opengl.GLSurfaceView
import android.os.Looper
import com.fugaif.imaslivedb.player.GachaClipReader
import com.fugaif.imaslivedb.player.GachaPlanes
import com.fugaif.imaslivedb.ui.theme.QS
import uniffi.imas_core.GachaClip
import uniffi.imas_core.GachaLight
import uniffi.imas_core.gachaClipInfos
import java.nio.ByteBuffer
import java.nio.ByteOrder
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10
import kotlin.concurrent.thread

/** 会場の絵 1 枚分の描き方。[rect] は画面の中の、絵を置く四角 (px。左・上・右・下)。 */
class GachaVenueLayer(val isStill: Boolean, val light: GachaLight, val rect: FloatArray, val opacity: Float = 1f)

/**
 * 会場の動画を読み、コアの決めた色を掛けて描く。iOS `GachaVenueRenderer` の移植。
 *
 * 動画には色が無く、光の層だけが入っている (詰め方は design/gacha3d/v2/pack.py)。
 * 描けない端末 (動画を読めない等) では地の色だけになり、札とリザルトはそのまま出る。
 */
class GachaVenueRenderer(private val context: Context, private val pillars: Int) : GLSurfaceView.Renderer {
    private val infos = gachaClipInfos().associateBy { it.clip }
    private val readers = HashMap<GachaClip, GachaClipReader>()

    @Volatile private var stills: List<GachaPlanes> = emptyList()

    /** 描くたびに GL のスレッドから呼ぶ。奥から順。引数は画面の幅と高さ (px)。 */
    @Volatile var layers: (Int, Int) -> List<GachaVenueLayer> = { _, _ -> emptyList() }

    private var program = 0
    private var textures = IntArray(0)
    private var width = 1
    private var height = 1
    private var shown: Pair<GachaClip, Int>? = null
    private var stillsUploaded = false

    init {
        check(Looper.myLooper() == Looper.getMainLooper())
        thread(name = "gacha-still", isDaemon = true) { stills = GachaClipReader.stills(context) }
    }

    /** 先に読み始める。描く直前に始めると頭のコマが遅れるので、1 つ前の場面のうちに呼ぶ。 */
    fun prepare(clip: GachaClip, hasPillars: Boolean = true) = synchronized(readers) {
        val info = infos[clip] ?: return@synchronized
        readers.getOrPut(clip) { GachaClipReader(context, info, if (hasPillars) pillars else 0, loops = clip == GachaClip.WAIT) }
        Unit
    }

    fun release(clips: Collection<GachaClip>) = synchronized(readers) { clips.forEach { readers.remove(it)?.stop() } }

    fun stop() {
        layers = { _, _ -> emptyList() }
        release(GachaClip.entries)
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        program = link()
        textures = IntArray(16)
        GLES30.glGenTextures(16, textures, 0)
        textures.forEach {
            GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, it)
            for ((k, v) in listOf(
                GLES30.GL_TEXTURE_MIN_FILTER to GLES30.GL_LINEAR, GLES30.GL_TEXTURE_MAG_FILTER to GLES30.GL_LINEAR,
                GLES30.GL_TEXTURE_WRAP_S to GLES30.GL_CLAMP_TO_EDGE, GLES30.GL_TEXTURE_WRAP_T to GLES30.GL_CLAMP_TO_EDGE
            )) GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, k, v)
            GLES30.glTexImage2D(GLES30.GL_TEXTURE_2D, 0, GLES30.GL_R8, 1, 1, 0, GLES30.GL_RED, GLES30.GL_UNSIGNED_BYTE, ByteBuffer.allocateDirect(1))
        }
        GLES30.glPixelStorei(GLES30.GL_UNPACK_ALIGNMENT, 1)
        shown = null
        stillsUploaded = false
    }

    override fun onSurfaceChanged(gl: GL10?, w: Int, h: Int) {
        width = w
        height = h
        GLES30.glViewport(0, 0, w, h)
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES30.glClearColor(QS.bg.red, QS.bg.green, QS.bg.blue, 1f)
        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
        if (program == 0) return
        GLES30.glUseProgram(program)
        GLES30.glEnable(GLES30.GL_BLEND)
        GLES30.glBlendFuncSeparate(GLES30.GL_SRC_ALPHA, GLES30.GL_ONE_MINUS_SRC_ALPHA, GLES30.GL_ONE, GLES30.GL_ONE)
        // 閉じた直後の 1 回だけ、手放した台本を引いて失敗することがある (そのコマは描かなくてよい)。
        val now = runCatching { layers(width, height) }.getOrDefault(emptyList())
        for (layer in now) {
            if (layer.opacity <= 0f) continue
            if (layer.isStill) {
                if (!uploadStills()) continue
            } else if (!uploadClip(layer.light)) continue
            val base = if (layer.isStill) 8 else 0
            for (i in 0 until 8) {
                GLES30.glActiveTexture(GLES30.GL_TEXTURE0 + i)
                GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, textures[base + i])
                GLES30.glUniform1i(GLES30.glGetUniformLocation(program, SAMPLERS[i]), i)
            }
            val u = layer.light.uniforms.toFloatArray()
            GLES30.glUniform4fv(GLES30.glGetUniformLocation(program, "u"), 18, u, 0)
            GLES30.glUniform2f(GLES30.glGetUniformLocation(program, "mode"), if (layer.isStill) 1f else 0f, layer.opacity)
            val r = layer.rect
            GLES30.glUniform4f(
                GLES30.glGetUniformLocation(program, "quad"),
                r[0] / width * 2 - 1, 1 - r[1] / height * 2, r[2] / width * 2 - 1, 1 - r[3] / height * 2
            )
            GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        }
    }

    /** 今のコマを GPU に送る。1 度も読めていなければ false。 */
    private fun uploadClip(light: GachaLight): Boolean {
        val reader = synchronized(readers) { readers[light.clip] }
        val f = reader?.frame(light.frame.toInt())
        if (f != null && shown != light.clip to f.index) {
            upload(0, f.a)
            upload(2, f.b)
            f.pillar?.let { upload(4, it) }
            shown = light.clip to f.index
        }
        return shown != null
    }

    private fun uploadStills(): Boolean {
        if (stillsUploaded) return true
        val s = stills.takeIf { it.size == 4 } ?: return false
        s.forEachIndexed { i, p -> upload(8 + i * 2, p) }
        stillsUploaded = true
        return true
    }

    private fun upload(at: Int, p: GachaPlanes) {
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, textures[at])
        GLES30.glTexImage2D(GLES30.GL_TEXTURE_2D, 0, GLES30.GL_R8, p.width, p.height, 0, GLES30.GL_RED, GLES30.GL_UNSIGNED_BYTE, p.y.rewound())
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, textures[at + 1])
        GLES30.glTexImage2D(GLES30.GL_TEXTURE_2D, 0, GLES30.GL_RG8, p.width / 2, p.height / 2, 0, GLES30.GL_RG, GLES30.GL_UNSIGNED_BYTE, p.uv.rewound())
    }

    private fun ByteBuffer.rewound(): ByteBuffer = duplicate().order(ByteOrder.nativeOrder()).apply { clear() }

    private fun link(): Int {
        fun shader(type: Int, source: String): Int {
            val s = GLES30.glCreateShader(type)
            GLES30.glShaderSource(s, source)
            GLES30.glCompileShader(s)
            val ok = IntArray(1)
            GLES30.glGetShaderiv(s, GLES30.GL_COMPILE_STATUS, ok, 0)
            if (ok[0] == 0) android.util.Log.e("GachaVenue", GLES30.glGetShaderInfoLog(s))
            return s
        }
        val p = GLES30.glCreateProgram()
        GLES30.glAttachShader(p, shader(GLES30.GL_VERTEX_SHADER, GachaVenueShader.VERTEX))
        GLES30.glAttachShader(p, shader(GLES30.GL_FRAGMENT_SHADER, GachaVenueShader.FRAGMENT))
        GLES30.glLinkProgram(p)
        val ok = IntArray(1)
        GLES30.glGetProgramiv(p, GLES30.GL_LINK_STATUS, ok, 0)
        return if (ok[0] == 0) 0 else p
    }

    private companion object {
        val SAMPLERS = arrayOf("aY", "aC", "bY", "bC", "cY", "cC", "dY", "dC")
    }
}

/** シェーダ。iOS の `GachaVenueShader` と同じ式 (直すときは両方)。 */
object GachaVenueShader {
    const val VERTEX = """#version 300 es
uniform vec4 quad;
out vec2 vUv;
void main() {
    vUv = vec2(float(gl_VertexID & 1), float(gl_VertexID >> 1));
    gl_Position = vec4(mix(quad.x, quad.z, vUv.x), mix(quad.y, quad.w, vUv.y), 0.0, 1.0);
}"""

    // uniforms (コアの GachaLight.uniforms):
    //  0 ペンライトの色・虹の強さ   1 照明の色・虹の強さ   2 舞台の色・柱の強さ   3 モニターの色・柱の先の高さ
    //  4 地・揺れ・粒の種          5 プチュン (有無・線の太さ・線の長さ・濃さ)
    //  6-15 柱の色と種類 (0 単色 1 SSR 2 UR)   16 柱の位置の係数   17 柱の本数
    const val FRAGMENT = """#version 300 es
precision highp float;
in vec2 vUv;
out vec4 outColor;
uniform vec4 u[18];
uniform vec2 mode;
uniform sampler2D aY, aC, bY, bC, cY, cC, dY, dC;

float raw(float v) { return (v * 255.0 - 16.0) / 219.0; }
float light(float v) { return max((exp2(raw(v) * 8.174925683) - 1.0) / 24.0, 0.0); }

const vec3 RB[7] = vec3[7](
    vec3(1.1804, 0.0232, 0.1494), vec3(1.1385, 0.2928, 0.0), vec3(1.0673, 0.7207, 0.0), vec3(0.0, 0.7517, 0.0197),
    vec3(0.0, 0.4929, 1.1444), vec3(0.2169, 0.0851, 1.2021), vec3(1.0247, 0.0953, 0.7547));

vec3 tonemap(vec3 c) {
    c = max(c, vec3(0.0));
    float peak = max(c.r, max(c.g, c.b));
    float t = 1.0 - exp(-1.30 * pow(peak, 1.32));
    float wash = pow(clamp((peak - 1.6) / 9.0, 0.0, 1.0), 0.85) * 0.85;
    vec3 o = t * (c / max(peak, 1e-6) * (1.0 - wash) + wash) + vec3(0.0030, 0.0025, 0.0048) * (1.0 - t);
    return clamp(mix(1.055 * pow(max(o, vec3(1e-9)), vec3(1.0 / 2.4)) - 0.055, o * 12.92, vec3(lessThanEqual(o, vec3(0.0031308)))), 0.0, 1.0);
}

void pillar(int i, float y, out vec3 col, out vec3 core) {
    vec4 p = u[6 + i];
    if (p.w < 0.5) { col = p.rgb; core = p.rgb * 0.8 + 0.12; return; }
    float q = mod(y * 9.0 + float(i) * 1.7, 7.0);
    int a = int(q);
    col = mix(RB[a % 7], RB[(a + 1) % 7], smoothstep(0.0, 1.0, q - float(a))) * 1.35;
    core = p.w > 1.5 ? vec3(5.0, 2.4, 0.375) : col * 0.7 + 0.35;
}

void main() {
    vec2 uv = vUv;
    vec3 acc;
    if (u[5].x > 0.5) {
        float y = abs(uv.y - 0.44), x = abs(uv.x - 0.5);
        float l = exp(-pow(y / u[5].y, 2.0)) * 6.0 + exp(-y / 0.012) * 0.35;
        acc = l * clamp((u[5].z - x) / 0.02, 0.0, 1.0) * u[5].w * vec3(0.9216, 0.8796, 0.7991);
    } else {
        float pen = light(texture(aY, uv).r);
        vec2 bs = texture(aC, uv).rg;
        float beam = light(bs.r), screen = light(bs.g), mon = 0.0;
        if (mode.x > 0.5) {
            mon = light(texture(cY, uv).r);
            vec2 p = texture(cC, uv).rg, b = texture(dC, uv).rg;
            float s = sin(u[4].y * 6.2831853), c = cos(u[4].y * 6.2831853);
            pen *= 1.0 + 0.38 * (s * (raw(p.r) * 2.0 - 1.0) + c * (raw(p.g) * 2.0 - 1.0));
            beam *= 1.0 + 0.42 * (s * (raw(b.r) * 2.0 - 1.0) + c * (raw(b.g) * 2.0 - 1.0));
        }
        vec2 h = texture(bC, uv).rg;
        float r = raw(h.r), b = raw(h.g);
        float sum = clamp(0.67327023 + 4.14757633 * r + 4.14345884 * b - 3.92670178 * r * r - 3.95890522 * b * b - 4.09508801 * r * b, 0.7, 1.95);
        vec3 hue = max(vec3(r, 1.0 - r - b, b), vec3(0.0)) * sum;
        acc = light(texture(bY, uv).r) * vec3(0.850, 0.639, 1.503) * u[4].x
            + pen * u[0].rgb + beam * u[1].rgb + screen * u[2].rgb + mon * u[3].rgb
            + hue * (pen * u[0].w + beam * u[1].w);
        if (u[2].w > 0.0 && mode.x < 0.5) {
            float up = clamp((uv.y - u[3].w) / 0.10, 0.0, 1.0);
            if (up > 0.0) {
                float X = uv.x * 2.0 - 1.0, n = u[17].x;
                float f = clamp((X * u[16].z - u[16].x) / (u[16].y - X * u[16].w), 0.0, n - 1.0);
                int i = int(clamp(floor(f), 0.0, max(n - 2.0, 0.0)));
                vec3 c0, k0, c1, k1;
                pillar(i, uv.y, c0, k0);
                pillar(min(i + 1, int(n) - 1), uv.y, c1, k1);
                float w = smoothstep(0.0, 1.0, (f - float(i) - 0.36) / 0.28);
                acc += (light(texture(cY, uv).r) * mix(c0, c1, w) + light(texture(cC, uv).r) * mix(k0, k1, w)) * up * u[2].w;
            }
        }
    }
    vec3 o = tonemap(acc);
    // 段差を隠す細かい粒
    float g = fract(sin(dot(floor(gl_FragCoord.xy) + u[4].z * 7.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    o += g * 0.019 * (1.0 - (o.r + o.g + o.b) / 3.0);
    outColor = vec4(o, mode.y);
}"""
}
