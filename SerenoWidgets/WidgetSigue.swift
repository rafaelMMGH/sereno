import SwiftUI
import WidgetKit

/// Solo lo que sigue, con un botón para marcarlo.
struct WidgetSigue: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Sigue", provider: Proveedor()) { entrada in
            VistaSigue(resumen: entrada.resumen)
        }
        .configurationDisplayName("Lo que sigue")
        .description("La siguiente actividad, para marcarla con un toque.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

private struct VistaSigue: View {
    let resumen: ResumenDeMomento?

    @Environment(\.widgetFamily) private var familia
    @Environment(\.widgetRenderingMode) private var modo

    var body: some View {
        let paleta = Paleta(modo)
        Group {
            if familia == .accessoryCircular {
                circulo(paleta)
            } else if let resumen {
                pequeno(resumen, paleta)
            } else {
                SinAbrir(paleta: paleta)
            }
        }
        .enWidget()
        .widgetURL(enlace)
    }

    /// El círculo del bloqueo solo marca: con un enlace, el toque abriría la app.
    private var enlace: URL? {
        if familia == .accessoryCircular, resumen?.siguiente != nil { return nil }
        return resumen.map { Enlace.momento($0.momento).url }
    }

    private func pequeno(_ resumen: ResumenDeMomento, _ paleta: Paleta) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(resumen.siguiente == nil ? resumen.momento.nombre : String(localized: "Sigue"))
                .texto(14)
                .foregroundStyle(paleta.secundario)
            Text(resumen.siguiente?.nombre ?? (resumen.cosas.isEmpty ? String(localized: "Nada por ahora") : String(localized: "Todo listo por ahora")))
                .texto(18, .semibold)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .foregroundStyle(paleta.tinta)
            Spacer(minLength: 6)
            if let siguiente = resumen.siguiente {
                Button(intent: Marcar(siguiente, en: resumen.dia)) {
                    HStack(spacing: 6) {
                        if let avance = siguiente.avance {
                            Text(avance).texto(16, .semibold)
                            Image(systemName: "plus").font(.system(size: 14, weight: .bold))
                        } else {
                            Text("Hecho").texto(16, .semibold)
                            Check(15)
                        }
                    }
                    .foregroundStyle(paleta.sobreHecho)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(paleta.hecho, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(siguiente.meta > 1 ? "Sumar una a \(siguiente.nombre)" : "Marcar \(siguiente.nombre) como hecho")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func circulo(_ paleta: Paleta) -> some View {
        if let resumen, let siguiente = resumen.siguiente {
            ZStack {
                AccessoryWidgetBackground().clipShape(.circle)
                Button(intent: Marcar(siguiente, en: resumen.dia)) {
                    Check(28)
                        .foregroundStyle(paleta.tinta)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay { Circle().strokeBorder(paleta.tinta, lineWidth: 4) }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .accessibilityLabel(siguiente.meta > 1 ? "Sumar una a \(siguiente.nombre)" : "Marcar \(siguiente.nombre) como hecho")
        } else {
            // Nada que marcar: el check sin aro, que ya no invita a tocar.
            ZStack {
                AccessoryWidgetBackground()
                Check(28).foregroundStyle(paleta.secundario)
            }
            .clipShape(.circle)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Nada por marcar ahora")
        }
    }
}
