import MetalKit
import SwiftUI

/// La esfera de Hoy: el sol de la mañana, el de la tarde o la luna, como una burbuja de vidrio.
struct Burbuja: View, Animatable {
    /// El instante con el que se dibujaron las imágenes: de ahí parte el movimiento, sin brinco.
    static let inicio: CGFloat = 11
    static let diametro: CGFloat = 156

    let paisaje: Paisaje
    /// Los segundos que lleva moviéndose.
    let tiempo: CGFloat
    /// De 0 a 1: con más, el sol brilla más.
    let luz: CGFloat
    let pulso: CGFloat
    /// Cuánto tiene de luna, de tarde, de nublado y de brillo. Al cambiar de momento va de uno a otro.
    private var mezcla: Numeros

    private let taller = TallerDeBurbujas.comun

    init(paisaje: Paisaje, tiempo: CGFloat = 0, luz: CGFloat = 0.8, pulso: CGFloat = 0) {
        self.paisaje = paisaje
        self.tiempo = tiempo
        self.luz = luz
        self.pulso = pulso
        let deNoche = paisaje.momento == .noche
        mezcla = Numeros(lista: [
            deNoche ? 1 : 0, paisaje.momento == .manana ? 0 : 1, paisaje.cubierto ? 0.86 : 0,
            deNoche || !paisaje.oscuro ? 1 : paisaje.cubierto ? 0.80 : 0.93,
        ])
    }

    nonisolated var animatableData: Numeros {
        get { mezcla }
        set { mezcla = newValue }
    }

    var body: some View {
        Group {
            if let tuberia = taller.tuberia {
                Lienzo(taller: taller, tuberia: tuberia, datos: datos)
            } else {
                Image(paisaje.astro).resizable().interpolation(.high)
                    .frame(width: Self.diametro / 0.985, height: Self.diametro / 0.985)
            }
        }
        .frame(width: Self.cuadro, height: Self.cuadro)
        .task { await taller.preparar() }
    }

    private var datos: [Float] {
        let m = mezcla.lista.map { Float(min(max($0, 0), 1)) }
        // La luna no se mueve por dentro: así, mientras nada llegue, no hay que volver a dibujarla.
        let soloLuna = m[0] == 1
        return [soloLuna ? 0 : Float(Self.inicio + tiempo), soloLuna ? 0 : Float(luz), Float(pulso)] + m + [Float(paisaje.fase), CodigoDeLaBurbuja.ocupa]
    }

    /// La burbuja más el lugar que necesita para ondular.
    static let cuadro = diametro / CGFloat(CodigoDeLaBurbuja.ocupa)
}

/// Prepara una sola vez lo que hace falta para dibujar. Mientras tanto, o si no se puede, queda la imagen.
@MainActor @Observable
final class TallerDeBurbujas {
    static let comun = TallerDeBurbujas()

    private(set) var tuberia: (any MTLRenderPipelineState)?
    @ObservationIgnored let aparato = MTLCreateSystemDefaultDevice()
    @ObservationIgnored private(set) lazy var cola = aparato?.makeCommandQueue()
    @ObservationIgnored private var trabajo: Task<Void, Never>?

    /// Quien la pida mientras se prepara espera a la misma.
    func preparar() async {
        let trabajo = trabajo ?? Task { await fabricar() }
        self.trabajo = trabajo
        await trabajo.value
    }

    private func fabricar() async {
        guard let aparato else { return }
        guard let codigo = try? await aparato.makeLibrary(source: CodigoDeLaBurbuja.texto, options: nil) else { return }
        let plan = MTLRenderPipelineDescriptor()
        plan.vertexFunction = codigo.makeFunction(name: "burbujaVertices")
        plan.fragmentFunction = codigo.makeFunction(name: "burbujaColor")
        plan.colorAttachments[0].pixelFormat = .bgra8Unorm
        tuberia = try? await aparato.makeRenderPipelineState(descriptor: plan)
    }
}

private struct Lienzo: UIViewRepresentable {
    let taller: TallerDeBurbujas
    let tuberia: any MTLRenderPipelineState
    let datos: [Float]

    func makeCoordinator() -> Pintor { Pintor() }

    func makeUIView(context: Context) -> MTKView {
        let vista = MTKView(frame: .zero, device: taller.aparato)
        vista.isOpaque = false
        vista.backgroundColor = .clear
        vista.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        vista.colorPixelFormat = .bgra8Unorm
        // El tamaño en pantalla cambia seguido; el dibujo no.
        vista.autoResizeDrawable = false
        vista.drawableSize = CGSize(width: 640, height: 640)
        // Cada cuadro lo pide la órbita.
        vista.isPaused = true
        vista.enableSetNeedsDisplay = false
        vista.isUserInteractionEnabled = false
        vista.delegate = context.coordinator
        return vista
    }

    func updateUIView(_ vista: MTKView, context: Context) {
        let pintor = context.coordinator
        guard pintor.datos != datos else { return }
        pintor.datos = datos
        pintor.tuberia = tuberia
        pintor.cola = taller.cola
        vista.draw()
    }

    @MainActor
    final class Pintor: NSObject, MTKViewDelegate {
        var datos: [Float] = []
        var tuberia: (any MTLRenderPipelineState)?
        var cola: (any MTLCommandQueue)?

        func mtkView(_ vista: MTKView, drawableSizeWillChange tamano: CGSize) {}

        func draw(in vista: MTKView) {
            guard let tuberia, !datos.isEmpty,
                  let pase = vista.currentRenderPassDescriptor, let hoja = vista.currentDrawable,
                  let orden = cola?.makeCommandBuffer(), let trazo = orden.makeRenderCommandEncoder(descriptor: pase)
            else { return }
            trazo.setRenderPipelineState(tuberia)
            trazo.setFragmentBytes(datos, length: MemoryLayout<Float>.stride * datos.count, index: 0)
            trazo.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            trazo.endEncoding()
            orden.present(hoja)
            orden.commit()
        }
    }
}
