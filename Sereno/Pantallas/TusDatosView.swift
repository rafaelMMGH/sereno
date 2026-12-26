import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Lo que se guarda desde «Tus datos»: un archivo «.sereno».
    static let copiaDeSereno = UTType(exportedAs: "app.sereno.copia", conformingTo: .data)
}

/// Cuánto hay guardado, las copias de cada día y cómo sacar una del iPhone o traerla de vuelta.
struct TusDatosView: View {
    let hoy: Dia

    @Environment(\.dismiss) private var cerrar
    @Environment(\.scenePhase) private var fase
    @State private var ahora: Contenido?
    @State private var guardadas: [Opcion] = []
    /// A la que se va a volver, mientras se confirma.
    @State private var porVolver: Opcion?
    /// A la que ya se volvió.
    @State private var vuelta: String?
    @State private var archivo: ArchivoDeCopia?
    @State private var guardando = false
    @State private var eligiendo = false
    @State private var problema: Problema?

    private var almacen: Almacen { .comun }

    /// Una copia a la que se puede volver.
    fileprivate struct Opcion: Identifiable, Sendable {
        let archivo: URL
        /// Sin valor, es la de antes de restaurar o una de fuera.
        let dia: Dia?
        let titulo: String
        let contenido: Contenido?
        /// La trajo la persona: se borra al terminar.
        var deFuera = false

        var id: URL { archivo }
    }

    private enum Problema {
        case noEsCopia, noSeGuardo
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let vuelta { yaVolvio(vuelta) } else { resumen }
                    copias
                }
                .padding(.horizontal, Tema.margen)
                .padding(.vertical, 14)
            }
            .scrollBounceBehavior(.basedOnSize)
            .alPie {
                VStack(spacing: 10) {
                    BotonDeVidrio("Guardar una copia", accion: exportar)
                    BotonDeVidrio("Restaurar desde un archivo", .secundario()) { eligiendo = true }
                    Text("La copia es un archivo: guárdalo donde quieras.")
                        .texto(13)
                        .foregroundStyle(Tema.secundario)
                        .multilineTextAlignment(.center)
                }
                .sobreLaPagina()
            }
            .foregroundStyle(Tema.tinta)
            .background(Tema.fondo.ignoresSafeArea())
            .navigationTitle("Tus datos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { BotonDeCerrar { cerrar() } } }
        }
        .task { await leer() }
        .sheet(item: $porVolver) { opcion in
            VolverView(ahora: ahora, titulo: opcion.titulo, contenido: opcion.contenido, boton: boton(opcion)) {
                porVolver = nil
                volver(a: opcion)
            }
        }
        .fileExporter(
            isPresented: $guardando, document: archivo, contentType: .copiaDeSereno, defaultFilename: "Sereno \(hoy.clave)"
        ) {
            archivo = nil
            if case .failure = $0 { problema = .noSeGuardo }
        }
        .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.copiaDeSereno]) {
            if case .success(let elegido) = $0 { traer(elegido) }
        }
        .alert(
            problema == .noEsCopia ? "Ese archivo no es una copia de Sereno" : "No se pudo guardar",
            isPresented: Binding { problema != nil } set: { if !$0 { problema = nil } }
        ) {} message: {
            Text(problema == .noEsCopia ? "Tus datos siguen como estaban." : "Inténtalo de nuevo.")
        }
    }

    // MARK: - Lo que se ve

    private var resumen: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: ahora.map { "\($0.textoDeActividades), \($0.textoDeMarcas)" } ?? " ").texto(17, .semibold)
            if let desde = ahora?.desde {
                Text("Desde el \(desde.diaYMes), en tu iPhone.").texto(15).foregroundStyle(Tema.secundario)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Tema.superficie, in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }

    private func yaVolvio(_ titulo: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Circulito(hecha: true).padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo).texto(17, .semibold)
                Text("Lo que había antes se guardó aparte.").texto(15).foregroundStyle(Tema.secundario)
                Button(action: deshacer) {
                    Text("Deshacer")
                        .texto(16, .semibold)
                        .foregroundStyle(Tema.enlace)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 6)
        .background(Tema.superficie, in: .rect(cornerRadius: 26))
    }

    @ViewBuilder
    private var copias: some View {
        if !guardadas.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Copias automáticas").texto(14, .semibold).accessibilityAddTraits(.isHeader)
                Text("Una por día de uso. Se quedan las últimas cinco.").texto(14)
                VStack(spacing: 0) {
                    ForEach(Array(guardadas.enumerated()), id: \.element.id) { i, opcion in
                        if i > 0 { Divider().padding(.horizontal, 20) }
                        fila(opcion)
                    }
                }
                .foregroundStyle(Tema.tinta)
                .background(Tema.superficie, in: .rect(cornerRadius: 26))
                .padding(.top, 12)
            }
            .foregroundStyle(Tema.secundario)
        }
    }

    private func fila(_ opcion: Opcion) -> some View {
        Button { porVolver = opcion } label: {
            HStack(spacing: 10) {
                Text(opcion.titulo).texto(16, .medium)
                Spacer(minLength: 8)
                Text(opcion.contenido?.textoDeActividades ?? "").texto(14).foregroundStyle(Tema.secundario)
                Image(systemName: "chevron.forward").font(.system(size: 13, weight: .semibold)).foregroundStyle(Tema.secundario)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .frame(minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(opcion.contenido == nil)
    }

    private func boton(_ opcion: Opcion) -> String {
        opcion.dia.map { String(localized: "Volver al \(nombre($0))") } ?? String(localized: "Usar esta copia")
    }

    /// «lunes 21» o, si ya tiene rato, «21 de noviembre».
    private func nombre(_ dia: Dia) -> String { dia > hoy.sumando(-14) ? dia.corto : dia.diaYMes }

    // MARK: - Lo que se hace

    /// Cada copia se abre para contar lo que tiene, fuera de la pantalla porque tarda.
    private func leer() async {
        ahora = try? Contenido(almacen.contenedor.mainContext)
        let copias = almacen.copias
        var porLeer = copias.todas.map { copia in
            Opcion(
                archivo: copia.archivo, dia: copia.dia,
                titulo: copia.dia == hoy ? String(localized: "Hoy, \(copia.dia.corto)") : nombre(copia.dia).conMayuscula, contenido: nil
            )
        }
        if FileManager.default.fileExists(atPath: copias.deAntes.path) {
            porLeer.append(Opcion(archivo: copias.deAntes, dia: nil, titulo: String(localized: "Antes de restaurar"), contenido: nil))
        }
        if guardadas.isEmpty { guardadas = porLeer }
        let lista = porLeer
        guardadas = await Task.detached {
            lista.map { Opcion(archivo: $0.archivo, dia: $0.dia, titulo: $0.titulo, contenido: try? Copias.abrir($0.archivo) { try Contenido($0) }) }
        }.value
    }

    private func exportar() {
        do {
            let copia = try almacen.exportar()
            defer { try? FileManager.default.removeItem(at: copia) }
            archivo = ArchivoDeCopia(datos: try Data(contentsOf: copia))
            guardando = true
        } catch { problema = .noSeGuardo }
    }

    private func traer(_ elegido: URL) {
        let permitido = elegido.startAccessingSecurityScopedResource()
        defer { if permitido { elegido.stopAccessingSecurityScopedResource() } }
        let copia = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).sereno")
        do {
            try FileManager.default.copyItem(at: elegido, to: copia)
            let contenido = try Copias.abrir(copia) { try Contenido($0) }
            porVolver = Opcion(archivo: copia, dia: nil, titulo: String(localized: "La copia"), contenido: contenido, deFuera: true)
        } catch {
            try? FileManager.default.removeItem(at: copia)
            problema = .noEsCopia
        }
    }

    private func volver(a opcion: Opcion) {
        do {
            try almacen.volver(a: opcion.archivo)
            if opcion.deFuera { try? FileManager.default.removeItem(at: opcion.archivo) }
            let texto = opcion.dia.map { String(localized: "Volviste al \(nombre($0))") } ?? String(localized: "Ya tienes lo de la copia")
            withAnimation { vuelta = texto }
            AccessibilityNotification.Announcement(texto).post()
            Task { await leer() }
        } catch { problema = .noSeGuardo }
    }

    private func deshacer() {
        do {
            try almacen.volver(a: almacen.copias.deAntes)
            withAnimation { vuelta = nil }
            Task { await leer() }
        } catch { problema = .noSeGuardo }
    }
}

private extension Contenido {
    var textoDeActividades: String { String(localized: "\(actividades) actividades") }
    var textoDeMarcas: String { String(localized: "\(marcas) marcas") }
}

/// Qué hay ahora y qué habría, antes de cambiarlo.
private struct VolverView: View {
    let ahora: Contenido?
    let titulo: String
    let contenido: Contenido?
    let boton: String
    let volver: () -> Void

    @Environment(\.dismiss) private var cerrar

    var body: some View {
        Hoja {
            VStack(alignment: .leading, spacing: 0) {
                Text("¿Volver a esta copia?")
                    .texto(22, .semibold)
                    .accessibilityAddTraits(.isHeader)
                Text("Reemplaza lo que tienes ahora. Lo de ahora se guarda aparte, por si cambias de idea.")
                    .texto(16)
                    .foregroundStyle(Tema.secundario)
                    .padding(.top, 8)
                HStack(spacing: 12) {
                    carta(String(localized: "Ahora"), ahora, Tema.fondo)
                    carta(titulo, contenido, Tema.hecho.opacity(0.14))
                }
                .padding(.vertical, 20)
                BotonDeVidrio("\(boton)", accion: volver)
                BotonDeVidrio("Cancelar", .secundario()) { cerrar() }.padding(.top, 10)
            }
        }
        .foregroundStyle(Tema.tinta)
        // El botón oscuro de atrás se traslucía por el vidrio de la hoja.
        .presentationBackground(Tema.superficie)
    }

    private func carta(_ titulo: String, _ contenido: Contenido?, _ fondo: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titulo).texto(14, .semibold).foregroundStyle(Tema.secundario)
            Text(contenido?.textoDeActividades ?? "").texto(17, .semibold)
            Text(contenido?.textoDeMarcas ?? "").texto(15).foregroundStyle(Tema.secundario)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(fondo, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

private struct ArchivoDeCopia: FileDocument {
    static let readableContentTypes = [UTType.copiaDeSereno]

    let datos: Data

    init(datos: Data) { self.datos = datos }

    init(configuration: ReadConfiguration) throws {
        guard let datos = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.datos = datos
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: datos) }
}

#if DEBUG
#Preview {
    TusDatosView(hoy: .hoy())
}
#endif
