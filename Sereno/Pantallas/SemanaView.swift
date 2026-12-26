import SwiftData
import SwiftUI

extension Semana {
    /// La luna que hubo el domingo de esa semana.
    var luna: String {
        let fase = Luna.fase(lunes.sumando(6).fecha(hora: 21, minuto: 0))
        return Paisaje(momento: .noche, fase: Luna.alReves(Locale.current.region?.identifier) ? 1 - fase : fase).icono
    }
}

/// El resumen de una semana: cuánto se hizo, cómo fue cada día y lo que mejor salió. No dice qué faltó.
struct SemanaView: View {
    let lunes: Dia
    let hoy: Dia
    let alAgregar: () -> Void

    @Environment(\.dismiss) private var cerrar
    @Query(sort: \Actividad.orden) private var actividades: [Actividad]

    var body: some View {
        let semana = Semana(actividades, lunes: lunes, hoy: hoy)
        ScrollViewReader { lector in
            ScrollView {
                VStack(spacing: 0) {
                    cielo(semana)
                    hoja(semana, lector)
                        .padding(.top, -44)
                }
            }
        }
        // Al jalar hacia abajo sigue el cielo.
        .background {
            VStack(spacing: 0) {
                Color(hex: 0x060918)
                Tema.fondo
            }
            .ignoresSafeArea()
        }
        .alPie {
            BotonDeVidrio("Listo") { cerrar() }
                .sobreLaPagina()
        }
        .foregroundStyle(Tema.tinta)
    }

    private func cielo(_ semana: Semana) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(Semana.titulo).texto(20, .bold).accessibilityAddTraits(.isHeader)
                Text(semana.fechas).texto(14).foregroundStyle(Color(hex: 0xC3CDF0))
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            // Lugar para la equis.
            .padding(.horizontal, 60)
            .frame(minHeight: 44)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            LunaConOrbita(luna: semana.luna, objetos: semana.objetos)
                .frame(height: 260)
        }
        .padding(.top, 16)
        .padding(.bottom, 64)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(colors: [Color(hex: 0x060918), Color(hex: 0x101A44), Color(hex: 0x1B2A66)], startPoint: .top, endPoint: .bottom)
                .overlay { Estrellas() }
                .accessibilityHidden(true)
        }
        .overlay(alignment: .topLeading) {
            Button { cerrar() } label: {
                Image(systemName: "xmark").font(.system(size: 17, weight: .medium)).frame(width: 44, height: 44).control()
            }
            .buttonStyle(.plain)
            .environment(\.colorScheme, .dark)
            .padding(16)
            .accessibilityLabel("Cerrar")
        }
    }

    private func hoja(_ semana: Semana, _ lector: ScrollViewProxy) -> some View {
        VStack(spacing: 30) {
            VStack(spacing: 4) {
                Text(semana.grande).texto(44, .bold)
                Text(semana.debajo).texto(16).foregroundStyle(Tema.gris)
            }
            .accessibilityElement(children: .combine)
            VStack(spacing: 14) {
                dias(semana)
                Text(semana.frase).texto(15).foregroundStyle(Tema.gris)
            }
            if !semana.mejores.isEmpty { mejores(semana) }
            UnaIdea(hoy: hoy, conEvidencia: false, lector: lector, alAgregar: alAgregar) {
                Text("Una idea para esta semana").texto(20, .bold).accessibilityAddTraits(.isHeader).padding(.horizontal, 4)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Tema.margen)
        .padding(.top, 26)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background(Tema.fondo, in: UnevenRoundedRectangle(topLeadingRadius: 36, topTrailingRadius: 36))
    }

    private func dias(_ semana: Semana) -> some View {
        let mejores = semana.floja ? [] : semana.mejoresDias
        return HStack(spacing: 0) {
            ForEach(DiaDeSemana.allCases) { dia in
                let cuenta = semana.dias[dia.rawValue], fecha = semana.lunes.sumando(dia.rawValue)
                VStack(spacing: 6) {
                    Text(dia.inicial).texto(12, .semibold).foregroundStyle(Tema.gris)
                    Text(verbatim: "\(fecha.numero)")
                        .texto(15, mejores.count <= 2 && mejores.contains(dia) ? .bold : .medium)
                        .foregroundStyle(cuenta.tocaban > 0 ? Tema.tinta : Tema.gris)
                        .frame(width: 42, height: 42)
                        .background { Anillo(parte: cuenta.parte ?? 0, grueso: 4) }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(fecha.corto.conMayuscula)
                .accessibilityValue(cuenta.tocaban == 0 ? String(localized: "Nada que contar") : cuenta.texto)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func mejores(_ semana: Semana) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(semana.floja ? "Lo que hiciste" : "Lo que mejor te salió")
                .texto(20, .bold)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 4)
            VStack(spacing: 0) {
                ForEach(semana.mejores) { mejor in
                    if mejor.id != semana.mejores.first?.id { Rectangle().fill(Tema.division).frame(height: 0.5).padding(.leading, 70) }
                    HStack(spacing: 12) {
                        ObjetoEnDisco(objeto: mejor.registro.objeto, disco: 46, lado: 38, fondo: Tema.discoDeRitmo)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(mejor.registro.nombre).texto(16, .medium)
                            Text(mejor.nota).texto(14).foregroundStyle(Tema.gris)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(mejor.cuenta.texto).texto(17, .bold).monospacedDigit()
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 18)
                    .padding(.vertical, 11)
                    .accessibilityElement(children: .combine)
                }
            }
            .carta(radio: 28)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// La luna con lo que se hizo girando alrededor. No se mueve: es para mirar un momento.
private struct LunaConOrbita: View {
    let luna: String
    let objetos: [String]

    /// Dónde va cada uno, en grados: los dos primeros por delante.
    private static let lugares: [Double] = [62, 128, 312, 205]
    private static let giro = -20.0 * .pi / 180, radio = CGSize(width: 150, height: 60)

    private static func punto(_ grados: Double, _ centro: CGPoint) -> CGPoint {
        let a = grados * .pi / 180, x = radio.width * cos(a), y = radio.height * sin(a)
        return CGPoint(x: centro.x + x * cos(giro) - y * sin(giro), y: centro.y + x * sin(giro) + y * cos(giro))
    }

    var body: some View {
        GeometryReader { marco in
            let centro = CGPoint(x: marco.size.width / 2, y: marco.size.height / 2)
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0x5A82FF).opacity(0.42), Color(hex: 0x5A82FF).opacity(0)], center: .center, startRadius: 0, endRadius: 140))
                    .frame(width: 280, height: 280)
                arco(180, 360, centro)
                discos(centro, delante: false)
                Image(luna).resizable().interpolation(.high).frame(width: 172, height: 172)
                arco(0, 180, centro)
                discos(centro, delante: true)
            }
            .frame(width: marco.size.width, height: marco.size.height)
        }
        // Los lugares están medidos de izquierda a derecha.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func arco(_ desde: Double, _ hasta: Double, _ centro: CGPoint) -> some View {
        Path { p in
            p.addLines(stride(from: desde, through: hasta, by: 3).map { Self.punto($0, centro) })
        }
        .stroke(Color(hex: 0x9FB4E8).opacity(0.75), lineWidth: 1.3)
    }

    private func discos(_ centro: CGPoint, delante: Bool) -> some View {
        ForEach(Array(zip(objetos, Self.lugares).enumerated()), id: \.offset) { _, pieza in
            if (pieza.1 < 180) == delante {
                let disco: CGFloat = delante ? 44 : 34
                ObjetoEnDisco(objeto: pieza.0, disco: disco, lado: disco - 7, fondo: Color(hex: 0xE3ECFB))
                    .padding(4)
                    .background(Color(hex: 0x2A3768), in: .circle)
                    .position(Self.punto(pieza.1, centro))
            }
        }
    }
}

#if DEBUG
#Preview {
    SemanaView(lunes: Semana.lunesPorVer(.hoy()), hoy: .hoy()) {}.modelContainer(try! Demostracion.contenedor())
}
#endif
