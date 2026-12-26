import SwiftData
import SwiftUI

@main
struct SerenoApp: App {
    @Environment(\.scenePhase) private var fase
    @State private var almacen = Almacen.comun

    init() {
        // Antes de terminar de abrir, para no perder el aviso que la abrió.
        Avisador.comun.preparar()
    }

    var body: some Scene {
        WindowGroup {
            RaizView(almacen: almacen).conApariencia()
        }
        .modelContainer(almacen.contenedor)
        .onChange(of: fase) { _, nueva in
            guard nueva == .active else { return }
            almacen.ponerAlDia()
            Agenda.ponerAlDia(almacen.contenedor.mainContext)
            Task { await PermisoDeAvisos.comun.leer() }
        }
    }
}

/// La bienvenida la primera vez; después, la app.
private struct RaizView: View {
    let almacen: Almacen
    /// Dónde conviene abrir justo después de la bienvenida.
    #if DEBUG
    @State private var momento = Demostracion.momento ?? .actual()
    #else
    @State private var momento = Momento.actual()
    #endif

    var body: some View {
        ZStack {
            Tema.fondo.ignoresSafeArea()
            if almacen.noAbre {
                RescateView(almacen: almacen).transition(.opacity)
            } else if almacen.faltaBienvenida {
                BienvenidaView(hoy: .hoy()) { inicio in
                    momento = inicio
                    withAnimation(.smooth(duration: 0.45)) { almacen.terminarBienvenida() }
                }
                .transition(.opacity)
            } else {
                PrincipalView(momento: momento).transition(.opacity)
            }
        }
    }
}
