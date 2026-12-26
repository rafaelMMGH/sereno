import SwiftUI

/// El botón que lleva a los avisos y a los datos, prende el clima y cambia el tema.
/// Elegir un tema no cierra el panel: el cambio se ve detrás.
struct BotonDeAjustes: View {
    let alAbrir: (Encima) -> Void

    @Environment(\.openURL) private var abrirEnlace
    @Environment(\.sobreLaNoche) private var sobreLaNoche
    @AppStorage(Apariencia.clave) private var apariencia = Apariencia.sistema
    @State private var eligiendo = false
    /// Mientras un panel se cierra, el sistema descarta que se vuelva a abrir. Se abre en cuanto termina.
    @State private var porAbrir = false
    @State private var visible = false
    /// Lo que se abre espera a que este panel se cierre.
    @State private var vaA: Encima?

    var body: some View {
        Button(action: abrir) { Image(systemName: "gearshape").font(.system(size: 17, weight: .medium)) }
            .accessibilityLabel("Avisos, datos, cielo y tema")
            .popover(isPresented: $eligiendo) {
                opciones
                    .presentationCompactAdaptation(.popover)
                    .preferredColorScheme(sobreLaNoche ? .dark : nil)
                    .onAppear {
                        visible = true
                        porAbrir = false
                    }
                    .onDisappear {
                        visible = false
                        if let destino = vaA {
                            vaA = nil
                            porAbrir = false
                            alAbrir(destino)
                        } else {
                            reabrir()
                        }
                    }
            }
            .onChange(of: eligiendo) { reabrir() }
    }

    private func abrir() {
        porAbrir = true
        eligiendo = true
    }

    /// Según cómo se cierre, el sistema avisa primero que desapareció o que ya no se elige: hay que esperar a los dos.
    private func reabrir() {
        if porAbrir, !visible, !eligiendo { abrir() }
    }

    private var opciones: some View {
        VStack(alignment: .leading, spacing: 12) {
            avisos
            Divider()
            datos
            Divider()
            sugerencias
            Divider()
            encabezado("Cielo")
            clima
            Divider()
            encabezado("Tema")
            Selector(titulo: "Tema", valor: $apariencia, opciones: Apariencia.allCases.map { ($0, $0.nombre) })
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 18)
        .frame(width: 306)
        .foregroundStyle(Tema.tinta)
    }

    private func encabezado(_ texto: LocalizedStringKey) -> some View {
        Text(texto)
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 6)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var clima: some View {
        let clima = ClimaDeTuZona.comun
        let sinPermiso = clima.prendido && clima.permiso == .no
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Con el clima de tu zona", isOn: Binding { clima.prendido } set: { clima.prender($0) })
                .font(.system(size: 17))
                .tint(Tema.hecho)
                .frame(minHeight: 44)
            Text(sinPermiso ? "Sin permiso de ubicación. El cielo usa el dibujo de cada etapa." : "Usa tu ubicación aproximada, solo cuando abres Hoy.")
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            // Open-Meteo pide su crédito con un enlace.
            Button { abrirEnlace(sinPermiso ? URL(string: UIApplication.openSettingsURLString)! : OpenMeteo.sitio) } label: {
                Text(sinPermiso ? "Abrir Ajustes" : "Datos del clima: Open-Meteo.com")
                    .font(.system(size: 13, weight: sinPermiso ? .semibold : .regular))
                    .underline(!sinPermiso)
                    .foregroundStyle(Tema.enlace)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isLink)
            .padding(.vertical, -6)
        }
        .padding(.horizontal, 6)
        .padding(.top, -8)
    }

    private var avisos: some View {
        let ajustes = AjustesDeAvisos.guardados
        let prendidos = PermisoDeAvisos.comun.estado == .si ? Momento.allCases.filter(ajustes.prendidos.contains) : []
        let horas = prendidos.map { momento in
            let hora = ajustes.hora(momento)
            return Dia.hoy().fecha(hora: hora.hora, minuto: hora.minuto).formatted(date: .omitted, time: .shortened)
        }
        let delResumen = PermisoDeAvisos.comun.estado == .si && ajustes.resumen.prendido
            ? [String(localized: "resumen los \(ajustes.resumen.dia.plural)")] : []
        let todos = horas + delResumen
        return fila("Avisos", todos.isEmpty ? String(localized: "Apagados") : todos.enLista.conMayuscula, .avisos)
    }

    private var sugerencias: some View {
        let sugerencias = Sugerencias.comun
        return VStack(alignment: .leading, spacing: 2) {
            Toggle("Sugerencias", isOn: Binding { sugerencias.prendidas } set: { sugerencias.prendidas = $0 })
                .font(.system(size: 17))
                .tint(Tema.hecho)
                .frame(minHeight: 36)
            Text("Una a la vez. Se calculan en tu iPhone.")
                .font(.system(size: 13))
                .foregroundStyle(Tema.secundario)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 6)
    }

    private var datos: some View {
        let hoy = Dia.hoy()
        let ultima = Almacen.comun.copias.todas.first?.dia
        let detalle = if ultima == hoy {
            String(localized: "Última copia: hoy")
        } else if let ultima {
            String(localized: "Última copia: \(ultima.diaYMes)")
        } else {
            String(localized: "Aún sin copias")
        }
        return fila("Tus datos", detalle, .datos)
    }

    private func fila(_ titulo: LocalizedStringKey, _ detalle: String, _ destino: Encima) -> some View {
        Button {
            vaA = destino
            eligiendo = false
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(.system(size: 17))
                    Text(detalle).font(.system(size: 13)).foregroundStyle(Tema.secundario)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.system(size: 13, weight: .semibold))
            }
            .padding(.horizontal, 6)
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
