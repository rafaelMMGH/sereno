import SwiftData
import SwiftUI

struct HoyView: View {
    let hoy: Dia
    @Binding var momento: Momento
    @Binding var ruta: [Ruta]
    /// Algo que decir un momento.
    let aviso: String?
    let espacio: Namespace.ID
    let abrir: (Encima) -> Void

    @Environment(\.modelContext) private var contexto
    @Environment(\.scenePhase) private var fase
    @Query private var actividades: [Actividad]
    @State private var gestion: Gestion?
    @State private var fallo = false
    /// Se mueve cuando llega la hora de una espera, para quitarla de la vista.
    @State private var ahora = Date.now

    private func lista(_ momento: Momento) -> Lista { Lista(actividades, momento: momento, dia: hoy) }

    /// Lo que cuenta hoy: los hábitos, aunque descansen, y lo que es solo de hoy.
    private var vigentes: [Actividad] { actividades.filter { $0.esHabito || $0.toca(hoy) } }
    private var enBlanco: Bool { vigentes.isEmpty }
    private var sinNada: Bool { !vigentes.contains { $0.momento == momento } }

    var body: some View {
        let lista = lista(momento)
        let esperas = esperas
        FichasView(
            momento: $momento, actividades: lista.todas, dia: hoy, esperas: esperas,
            vacio: enBlanco ? .dia : sinNada ? .momento : lista.todas.isEmpty ? .hoy : nil,
            sinEstrenar: actividades.allSatisfy(\.marcas.isEmpty), aviso: aviso, espacio: espacio, avance: avance,
            marcar: marcar, gestionar: { gestion = $0 }, abrirHabito: { ruta = [.habito($0.id)] }, abrir: abrir
        )
        .task(id: esperas.values.min()) {
            guard let proxima = esperas.values.min() else { return }
            try? await Task.sleep(for: .seconds(max(proxima.timeIntervalSinceNow, 0) + 0.5))
            if !Task.isCancelled { ahora = .now }
        }
        .onChange(of: fase) { ahora = .now }
        .task(id: fase) {
            // Solo mientras Hoy está a la vista. Él decide si ya toca preguntar.
            while fase == .active, !Task.isCancelled {
                await ClimaDeTuZona.comun.ponerAlDia()
                try? await Task.sleep(for: .seconds(300))
            }
        }
        .hojasDeGestion($gestion, hoy: hoy)
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    /// «2 de 6», para quien no ve la pantalla.
    private func avance(_ momento: Momento) -> String {
        let todas = lista(momento).todas
        return todas.isEmpty ? "" : String(localized: "\(todas.count { $0.hecha(hoy) }) de \(todas.count)")
    }

    /// Solo se anuncia lo que de verdad va a llegar.
    private var esperas: [UUID: Date] {
        guard PermisoDeAvisos.comun.estado == .si, AjustesDeAvisos.guardados.silenciado != hoy.clave else { return [:] }
        let pendientes = Espera.pendientes(actividades, dia: hoy, ahora: ahora)
        return Dictionary(uniqueKeysWithValues: pendientes.map { ($0.actividad.id, $0.fecha) })
    }

    private func marcar(_ actividad: Actividad, _ hecha: Bool) {
        do {
            try Diario(contexto: contexto).marcar(actividad, hecha: hecha, en: hoy)
        } catch {
            fallo = true
        }
    }
}
