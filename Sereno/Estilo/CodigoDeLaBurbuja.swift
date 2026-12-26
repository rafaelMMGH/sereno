/// El dibujo de la burbuja, en Metal: el sol de la mañana, el de la tarde y la luna con su fase.
/// Va como texto y se prepara al abrir la app, así el proyecto compila sin instalar las herramientas de Metal de Xcode.
enum CodigoDeLaBurbuja {
    /// Qué parte del cuadro ocupa la burbuja: lo demás es para que pueda ondular.
    static let ocupa: Float = 0.96

    static let texto = """
    #include <metal_stdlib>
    using namespace metal;

    // `luna`, `calor` y `palido` van de 0 a 1: entre dos momentos, el dibujo pasa de uno a otro.
    struct Datos { float tiempo, luz, pulso, luna, calor, palido, atenua, fase, ocupa; };
    struct Punto { float4 lugar [[position]]; float2 p; };

    vertex Punto burbujaVertices(uint i [[vertex_id]]) {
        float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1);
        return { float4(p, 0, 1), float2(p.x, -p.y) };
    }

    static float azar(float3 p) {
        p = fract(p * float3(0.1031, 0.1030, 0.0973));
        p += dot(p, p.yxz + 33.33);
        return fract((p.x + p.y) * p.z);
    }

    static float ruido(float3 p) {
        float3 i = floor(p), f = fract(p);
        f = f * f * f * (f * (f * 6 - 15) + 10);
        float4 a = float4(azar(i), azar(i + float3(1, 0, 0)), azar(i + float3(0, 1, 0)), azar(i + float3(1, 1, 0)));
        float4 b = float4(azar(i + float3(0, 0, 1)), azar(i + float3(1, 0, 1)), azar(i + float3(0, 1, 1)), azar(i + float3(1, 1, 1)));
        float4 c = mix(a, b, f.z);
        return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y) * 2 - 1;
    }

    static float nube(float3 p) { return ruido(p) * 0.72 + ruido(p * 2.03 + 7.1) * 0.2 + ruido(p * 4.1 + 3.3) * 0.08; }

    // Un reflejo curvo pegado a la orilla, como el de una ventana.
    static float arco(float2 p, float angulo, float abre, float dentro, float fuera) {
        float r = length(p), a = atan2(p.y, p.x) - angulo;
        a = abs(a - 2 * M_PI_F * round(a / (2 * M_PI_F)));
        float puntas = 1 - smoothstep(abre * 0.35, abre, a);
        float grueso = mix(0.3, 1.0, puntas) * (fuera - dentro) * 0.5, medio = (dentro + fuera) * 0.5;
        return puntas * (1 - smoothstep(grueso * 0.35, grueso, abs(r - medio)));
    }

    // MARK: - El sol

    static float3 sol(float3 n, float borde, float t, float luz, float calor, float palido) {
        float3 w = float3(nube(n * 1.1 + float3(0, t * 0.07, 0)), nube(n * 1.1 + float3(5.2, 1.3, t * 0.06)), nube(n * 1.1 + 9.4));
        float g = nube(n * float3(1.2, 1.6, 1.2) + w * 1.25);
        float k = smoothstep(-1.0, 0.86, dot(n, normalize(float3(-0.45, -0.62, 0.64))) + g * 0.20);
        // Por la mañana, durazno y coral; por la tarde, oro y ámbar.
        float3 bajo = mix(float3(1.00, 0.42, 0.38), float3(1.00, 0.40, 0.03), calor);
        float3 medio = mix(float3(1.00, 0.64, 0.38), float3(1.00, 0.63, 0.05), calor);
        float3 alto = mix(float3(1.00, 0.86, 0.58), float3(1.00, 0.85, 0.26), calor);
        float3 color = k < 0.5 ? mix(bajo, medio, smoothstep(0.0, 0.5, k)) : mix(medio, alto, smoothstep(0.5, 1.0, k));
        color = mix(color, alto, smoothstep(0.35, 1.0, abs(sin(g * 5.2 + w.x * 2.0 + t * 0.2))) * 0.10);
        // La luz que sale de adentro, más viva mientras más se ha hecho, y la orilla de vidrio.
        float2 c = n.xy - float2(-0.16, -0.20);
        color = mix(color, float3(1.0, 0.98, 0.88), saturate((0.50 + 0.17 * luz) * exp(-dot(c, c) * 3.4)));
        color = mix(color, mix(float3(1.0, 0.86, 0.78), float3(1.0, 0.93, 0.66), calor), pow(borde, 2.6) * 0.62);
        return mix(color, mix(float3(0.80, 0.85, 0.91), float3(0.985, 0.985, 0.97), k), palido);
    }

    // MARK: - La luna

    // x, y sobre el disco; radio; hondura.
    constant float4 crateres[22] = {
        float4(-0.30, -0.42, 0.15, 1.0), float4(0.34, -0.50, 0.10, 0.9), float4(0.52, -0.10, 0.14, 1.0), float4(-0.62, 0.02, 0.12, 0.9),
        float4(-0.12, 0.10, 0.09, 0.8), float4(0.20, 0.30, 0.19, 1.0), float4(-0.40, 0.46, 0.15, 1.0), float4(0.02, 0.68, 0.11, 0.9),
        float4(0.58, 0.44, 0.10, 0.9), float4(0.06, -0.20, 0.06, 0.7), float4(-0.02, -0.70, 0.09, 0.8), float4(0.76, 0.20, 0.07, 0.8),
        float4(-0.66, -0.36, 0.08, 0.8), float4(-0.24, -0.12, 0.05, 0.7), float4(0.36, 0.02, 0.05, 0.7), float4(-0.44, 0.20, 0.055, 0.7),
        float4(0.40, 0.72, 0.07, 0.8), float4(-0.16, 0.36, 0.05, 0.7), float4(-0.70, 0.46, 0.07, 0.8), float4(0.62, -0.46, 0.07, 0.8),
        float4(0.16, -0.42, 0.045, 0.6), float4(-0.42, -0.70, 0.07, 0.8)
    };

    static float relieve(float3 n) {
        float h = 0;
        for (int i = 0; i < 22; i++) {
            float4 c = crateres[i];
            float d = distance(n, float3(c.xy, sqrt(max(0.0, 1 - dot(c.xy, c.xy))))) / c.z;
            h += (exp(-pow((d - 1.04) * 5.0, 2.0)) * 0.22 - (1 - smoothstep(0.45, 0.95, d))) * c.z * c.w;
        }
        return h + nube(n * 3.4) * 0.010;
    }

    // `fase`: 0 es luna nueva y 0.5, llena. `clara` regresa qué tanto le da el sol a este punto.
    static float3 luna(float3 n, float borde, float fase, thread float &clara) {
        const float paso = 0.012;
        float3 tx = normalize(cross(n, abs(n.y) < 0.9 ? float3(0, 1, 0) : float3(1, 0, 0))), ty = cross(n, tx);
        float h = relieve(n), hx = relieve(normalize(n + tx * paso)), hy = relieve(normalize(n + ty * paso));
        float3 b = normalize(n - (tx * (hx - h) + ty * (hy - h)) / paso * 0.24);

        float a = 2 * M_PI_F * fase, llena = -cos(a);
        float3 rumbo = normalize(float3(sin(a), -0.10, llena));
        // De frente no habría sombras: con la luna llena, los cráteres se alumbran de lado.
        float3 deLado = normalize(mix(rumbo, float3(-0.50, -0.62, 0.60), smoothstep(0.35, 1.0, llena) * 0.62));
        clara = mix(smoothstep(-0.04, 0.30, dot(n, rumbo)), 1.0, smoothstep(0.93, 1.0, llena));

        float mares = smoothstep(-0.02, 0.45, nube(n * 1.55 + float3(2.3, 0.4, 1.1)));
        float3 suelo = mix(float3(0.93, 0.945, 0.985), float3(0.56, 0.62, 0.80), mares * 0.95) * (1 + nube(n * 7.0) * 0.05);
        float3 dia = suelo * (0.52 + 0.56 * saturate(dot(b, deLado))) + float3(0.03, 0.04, 0.09);
        dia = mix(dia, float3(0.86, 0.90, 1.0), pow(borde, 3.0) * 0.35);
        float3 noche = mix(float3(0.075, 0.095, 0.215), float3(0.130, 0.165, 0.345), saturate(0.5 + h * 1.6 + 0.25 * dot(b, float3(-0.5, -0.6, 0.6))));
        noche += float3(0.36, 0.46, 0.86) * pow(borde, 3.2) * 0.85;
        return mix(noche, dia, clara);
    }

    // MARK: - La burbuja

    fragment float4 burbujaColor(Punto e [[stage_in]], constant Datos &d [[buffer(0)]]) {
        float2 p = e.p / d.ocupa;
        float late = sin(d.pulso * M_PI_F);
        // El sol ondula cuando algo le llega; la luna es de piedra.
        p /= 1 + 0.022 * late * (1 - d.luna) * sin(3 * atan2(p.y, p.x) + d.tiempo * 7);
        float r = length(p), pixel = fwidth(r);
        float dentro = 1 - smoothstep(1 - pixel * 1.5, 1.0, r);
        if (dentro <= 0) return float4(0);

        float z = sqrt(max(0.0, 1 - r * r)), borde = 1 - z;
        float3 n = float3(p, z);

        // Los reflejos del vidrio.
        float ventana = arco(p, -2.25, 0.80, 0.74, 0.90), rebote = arco(p, 0.85, 0.75, 0.86, 0.945);
        float2 q = p - float2(-0.36, -0.46), m = float2(dot(q, float2(0.77, -0.64)), dot(q, float2(0.64, 0.77))) * float2(3.4, 6.6);
        float mancha = exp(-dot(m, m));

        float3 color = 0;
        if (d.luna < 1) {
            float3 c = sol(n, borde, d.tiempo, d.luz, d.calor, d.palido);
            color += mix(c, float3(1), saturate(ventana * 0.62 + rebote * 0.42 + mancha * 0.42 + late * 0.16)) * (1 - d.luna);
        }
        if (d.luna > 0) {
            float clara = 0;
            float3 c = luna(n, borde, d.fase, clara);
            color += mix(c, float3(1), saturate((ventana * 0.34 + mancha * 0.12) * mix(0.45, 1.0, clara) + rebote * 0.24 + late * 0.10)) * d.luna;
        }
        return float4(saturate(color * d.atenua), 1) * dentro;
    }
    """
}
