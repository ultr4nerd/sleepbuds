import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var bluetooth: SleepbudsBluetooth
    @State private var volume = 15.0
    @State private var minutes = 0
    @State private var lastCommand: String?
    @State private var diagnosticTarget: UUID?
    @State private var confirmDiagnostic = false

    private var connected: [Bud] { bluetooth.buds.filter(\.connected) }
    private var availableNames: [String] {
        let lists = connected.map { bud in Set(bud.sounds.compactMap { BudProtocol.names[$0] }) }
        guard var common = lists.first else { return [] }
        for list in lists.dropFirst() { common.formIntersection(list) }
        return common.sorted()
    }
    private func soundID(named name: String, for bud: Bud) -> UInt16? {
        bud.sounds.first { BudProtocol.names[$0] == name }
    }
    private func play(_ name: String) {
        for bud in connected {
            if let id = soundID(named: name, for: bud) {
                bluetooth.play(bud.id, sound: id, volume: UInt8(volume), seconds: UInt16(minutes * 60))
            }
        }
        lastCommand = "Enviado: \(name). Escucha cada audífono para comprobarlo."
    }
    var body: some View {
        NavigationStack {
            List {
                Section("Tus audífonos") {
                    Text("Saca los dos del estuche y conéctalos para controlarlos juntos.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button(bluetooth.scanning ? "Detener búsqueda" : "Buscar audífonos") {
                        if bluetooth.scanning { bluetooth.stopScan() } else { bluetooth.scan() }
                    }
                    if bluetooth.buds.isEmpty {
                        Text(bluetooth.scanning ? "Buscando…" : "Aún no hay audífonos detectados.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(bluetooth.buds) { bud in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(bud.name).font(.headline)
                                Text(bud.connected ? "Conectado" + (bud.battery.map { " · Batería \($0)%" } ?? "") : bud.message)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(bud.connected ? "Desconectar" : "Conectar") {
                                if bud.connected { bluetooth.disconnect(bud.id) } else { bluetooth.connect(bud.id) }
                            }.buttonStyle(.bordered)
                        }
                    }
                }
                if !connected.isEmpty {
                    Section {
                        Text("Consulta experimental del espacio en cada audífono. No envía sonidos ni órdenes de borrado. Los valores aún no están verificados.")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(connected) { bud in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(bud.name).font(.subheadline.bold())
                                    Spacer()
                                    Button("Consultar") { diagnosticTarget = bud.id; confirmDiagnostic = true }
                                        .buttonStyle(.bordered)
                                        .disabled(!bud.diagnosticAvailable || bud.diagnosticAttempted || bluetooth.diagnosticInProgress)
                                }
                                if !bud.diagnosticAvailable { Text("Esperando servicio de diagnóstico…").font(.caption) }
                                if let message = bud.diagnosticMessage { Text(message).font(.caption).foregroundStyle(.secondary) }
                                if let capacity = bud.capacity {
                                    Text("Libre: \(ByteCountFormatter.string(fromByteCount: Int64(capacity.freeBytes), countStyle: .decimal)) · Total: \(ByteCountFormatter.string(fromByteCount: Int64(capacity.totalBytes), countStyle: .decimal))")
                                        .font(.subheadline)
                                    Text("Máximo por archivo: \(ByteCountFormatter.string(fromByteCount: Int64(capacity.maxFileBytes), countStyle: .decimal)) · Máximo de sonidos: \(capacity.maxSounds)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: { Text("Diagnóstico de almacenamiento") }
                    Section("Reproducción") {
                        if connected.count < 2 {
                            Label("Solo hay un audífono conectado. El sonido se enviará solo a ese audífono.", systemImage: "exclamationmark.circle")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        HStack { Text("Volumen"); Slider(value: $volume, in: 0...100, step: 1); Text("\(Int(volume))").monospacedDigit() }
                        Button("Aplicar volumen a los conectados") {
                            for bud in connected { bluetooth.setVolume(bud.id, volume: UInt8(volume)) }
                            lastCommand = "Volumen enviado."
                        }
                        Picker("Apagar después de", selection: $minutes) {
                            Text("No apagar").tag(0)
                            ForEach([15, 30, 45, 60], id: \.self) { Text("\($0) minutos").tag($0) }
                        }
                        Button("Detener sonido", role: .destructive) {
                            for bud in connected { bluetooth.stop(bud.id) }
                            lastCommand = "Comando para detener enviado."
                        }
                        if let lastCommand { Text(lastCommand).font(.caption).foregroundStyle(.secondary) }
                    }
                    Section {
                        if availableNames.isEmpty {
                            Text("Esperando la lista de sonidos de los audífonos conectados…").foregroundStyle(.secondary)
                        }
                        ForEach(availableNames, id: \.self) { name in
                            Button { play(name) } label: { Label(name, systemImage: "play.circle.fill") }
                        }
                    } header: { Text("Sonidos disponibles") } footer: {
                        Text("Se muestran sonidos conocidos presentes en todos los audífonos conectados. El temporizador y el volumen se aplican al seleccionar un sonido.")
                    }
                }
            }
            .navigationTitle("Sleepbuds")
            .confirmationDialog("Se enviará una consulta experimental de capacidad por Bluetooth. No se enviarán archivos ni órdenes de borrado. Mantén el audífono fuera del oído.", isPresented: $confirmDiagnostic, titleVisibility: .visible) {
                Button("Consultar capacidad") { if let id = diagnosticTarget { bluetooth.queryCapacity(id) } }
                Button("Cancelar", role: .cancel) { diagnosticTarget = nil }
            }
        }
    }
}
