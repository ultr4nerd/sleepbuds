import Foundation
import CoreBluetooth

struct Bud: Identifiable {
    let id: UUID
    var name: String
    var connected = false
    var battery: Int?
    var firmware = "—"
    var serial = "—"
    var sounds: [UInt16] = []
    var audio: Data?
    var settings: Data?
    var message = "Detectado"
    var capacity: TumbleDeviceProperties?
    var diagnosticMessage: String?
    var diagnosticAttempted = false
    var diagnosticAvailable = false
}

final class SleepbudsBluetooth: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var buds: [Bud] = []
    @Published var status = "Iniciando Bluetooth…"
    @Published var scanning = false
    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var characteristics: [UUID: [CBUUID: CBCharacteristic]] = [:]
    private var pendingAudio: [UUID: Data] = [:]
    private enum DiagnosticPhase { case subscribing, awaitingResponse }
    private var diagnosticPhase: DiagnosticPhase?
    private var diagnosticBud: UUID?
    private var diagnosticTimeout: DispatchWorkItem?
    @Published private(set) var diagnosticInProgress = false

    override init() { super.init(); central = CBCentralManager(delegate: self, queue: .main) }
    private func update(_ id: UUID, _ action: (inout Bud) -> Void) {
        guard let index = buds.firstIndex(where: { $0.id == id }) else { return }
        action(&buds[index])
    }
    func scan() {
        guard central.state == .poweredOn else { status = "Bluetooth no está disponible"; return }
        scanning = true
        status = "Buscando… saca los audífonos del estuche"
        central.scanForPeripherals(withServices: nil)
    }
    func stopScan() { central.stopScan(); scanning = false; status = "Búsqueda detenida" }
    func connect(_ id: UUID) {
        guard let p = peripherals[id] else { return }
        update(id) { $0.message = "Conectando…" }
        central.connect(p)
    }
    func disconnect(_ id: UUID) { if let p = peripherals[id] { central.cancelPeripheralConnection(p) } }
    func refresh(_ id: UUID) {
        guard let p = peripherals[id], p.state == .connected else { return }
        for c in characteristics[id, default: [:]].values where c.properties.contains(.read) { p.readValue(for: c) }
    }
    func play(_ id: UUID, sound: UInt16, volume: UInt8, seconds: UInt16) {
        writeAudio(id, data: BudProtocol.frame(playing: true, volume: volume, sound: sound, seconds: seconds))
    }
    func stop(_ id: UUID) { writeAudio(id, data: BudProtocol.frame(playing: false, volume: 0, sound: 0xffa0)) }
    func setVolume(_ id: UUID, volume: UInt8) {
        guard let data = buds.first(where: { $0.id == id })?.audio, data.count >= 12 else { return }
        var bytes = [UInt8](data.prefix(12)); bytes[1] = volume
        writeAudio(id, data: Data(bytes))
    }
    private func writeAudio(_ id: UUID, data: Data) {
        guard let p = peripherals[id], p.state == .connected, let c = characteristics[id]?[BudProtocol.audio] else { update(id) { $0.message = "Audio no disponible" }; return }
        if c.properties.contains(.write) {
            pendingAudio[id] = data
            p.writeValue(data, for: c, type: .withResponse)
            update(id) { $0.message = "Enviando comando…" }
        } else if c.properties.contains(.writeWithoutResponse) {
            p.writeValue(data, for: c, type: .withoutResponse)
            update(id) { $0.message = "Enviado sin confirmación; verifica el sonido" }
        }
    }
    // Experimental: match the reference implementation, and read back immediately.
    func setPhoneFree(_ id: UUID, enabled: Bool) {
        guard let p = peripherals[id], p.state == .connected, let c = characteristics[id]?[BudProtocol.settings], c.properties.contains(.write) else { return }
        p.writeValue(Data([enabled ? 1 : 0, 0, 0, 0]), for: c, type: .withResponse)
        update(id) { $0.message = "Configurando modo sin teléfono…" }
    }
    // One explicit query per connection. A timed-out request is never retried on
    // the same connection, avoiding attribution of a late reply to a new request.
    func queryCapacity(_ id: UUID) {
        guard diagnosticBud == nil, let bud = buds.first(where: { $0.id == id }),
              !bud.diagnosticAttempted, let p = peripherals[id], p.state == .connected,
              let c = characteristics[id]?[BudProtocol.controlPoint] else { return }
        guard c.properties.contains(.write), c.properties.contains(.notify) || c.properties.contains(.indicate) else {
            update(id) { $0.diagnosticAttempted = true; $0.diagnosticMessage = "Este audífono no ofrece los permisos necesarios para la consulta." }
            return
        }
        diagnosticBud = id
        diagnosticInProgress = true
        diagnosticPhase = .subscribing
        update(id) { $0.diagnosticAttempted = true; $0.capacity = nil; $0.diagnosticMessage = "Preparando consulta…" }
        let timeout = DispatchWorkItem { [weak self] in
            guard let self = self, self.diagnosticBud == id else { return }
            self.finishDiagnostic(id, message: "La consulta no respondió. Desconecta y vuelve a conectar antes de intentar de nuevo.")
        }
        diagnosticTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: timeout)
        if c.isNotifying { sendCapacityQuery(p, c) } else { p.setNotifyValue(true, for: c) }
    }
    private func sendCapacityQuery(_ p: CBPeripheral, _ c: CBCharacteristic) {
        guard diagnosticBud == p.identifier, diagnosticPhase == .subscribing else { return }
        diagnosticPhase = .awaitingResponse // Set before writing so fast notifications aren't lost.
        update(p.identifier) { $0.diagnosticMessage = "Consultando capacidad…" }
        p.writeValue(Data([0x01, 0x03]), for: c, type: .withResponse)
    }
    private func finishDiagnostic(_ id: UUID, message: String, capacity: TumbleDeviceProperties? = nil) {
        guard diagnosticBud == id else { return }
        diagnosticTimeout?.cancel(); diagnosticTimeout = nil
        diagnosticBud = nil; diagnosticPhase = nil; diagnosticInProgress = false
        update(id) { $0.diagnosticMessage = message; $0.capacity = capacity }
    }
    func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        guard c.uuid == BudProtocol.controlPoint, diagnosticBud == p.identifier, diagnosticPhase == .subscribing else { return }
        if let error { finishDiagnostic(p.identifier, message: "No se pudo preparar la consulta: \(error.localizedDescription)"); return }
        guard c.isNotifying else { finishDiagnostic(p.identifier, message: "No se pudieron activar las notificaciones."); return }
        sendCapacityQuery(p, c)
    }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        status = central.state == .poweredOn ? "Bluetooth listo" : "Bluetooth no disponible o sin permiso (\(central.state.rawValue))"
        if central.state != .poweredOn { scanning = false }
    }
    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? p.name ?? ""
        guard ["sleepbud", "drowsy"].contains(where: { name.lowercased().contains($0) }) else { return }
        peripherals[p.identifier] = p
        if !buds.contains(where: { $0.id == p.identifier }) { buds.append(Bud(id: p.identifier, name: name)) }
    }
    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        update(p.identifier) { $0.connected = true; $0.message = "Conectado; descubriendo servicios…" }
        p.delegate = self; p.discoverServices(nil)
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        update(p.identifier) { $0.connected = false; $0.message = error?.localizedDescription ?? "No se pudo conectar" }
    }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        if diagnosticBud == p.identifier { finishDiagnostic(p.identifier, message: "Se desconectó durante la consulta.") }
        characteristics[p.identifier] = nil; pendingAudio[p.identifier] = nil
        update(p.identifier) { $0.connected = false; $0.diagnosticAttempted = false; $0.diagnosticAvailable = false; $0.message = error?.localizedDescription ?? "Desconectado" }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        if let error { update(p.identifier) { $0.message = error.localizedDescription }; return }
        for service in p.services ?? [] { p.discoverCharacteristics(nil, for: service) }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error { update(p.identifier) { $0.message = error.localizedDescription }; return }
        for c in service.characteristics ?? [] {
            if service.uuid == BudProtocol.updateService && c.uuid == BudProtocol.controlPoint {
                characteristics[p.identifier, default: [:]][c.uuid] = c
                update(p.identifier) { $0.diagnosticAvailable = true }
                continue // Never subscribe or send a command until the user requests it.
            }
            guard BudProtocol.readable.contains(c.uuid) else { continue }
            characteristics[p.identifier, default: [:]][c.uuid] = c
            if c.properties.contains(.read) { p.readValue(for: c) }
            if c.properties.contains(.notify) { p.setNotifyValue(true, for: c) }
        }
        update(p.identifier) { $0.message = "Servicios descubiertos" }
    }
    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        if c.uuid == BudProtocol.controlPoint {
            guard diagnosticBud == p.identifier, diagnosticPhase == .awaitingResponse else { return }
            if let error { finishDiagnostic(p.identifier, message: "Error al recibir la respuesta: \(error.localizedDescription)"); return }
            guard let data = c.value else { return }
            let bytes = [UInt8](data)
            // Ignore unrelated notifications, not a response to this command.
            guard bytes.count < 3 || (bytes[1] == 0x01 && bytes[2] == 0x03) else { return }
            do {
                let properties = try TumbleDeviceProperties.decode(data)
                finishDiagnostic(p.identifier, message: "Respuesta recibida; interpretación experimental.", capacity: properties)
            } catch {
                finishDiagnostic(p.identifier, message: "Respuesta no reconocida: \(String(describing: error))")
            }
            return
        }
        if let error { update(p.identifier) { $0.message = "Lectura: \(error.localizedDescription)" }; return }
        guard let data = c.value else { return }
        update(p.identifier) { bud in
            switch c.uuid {
            case BudProtocol.battery: bud.battery = data.first.map(Int.init)
            case BudProtocol.firmware: bud.firmware = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .controlCharacters) ?? "—"
            case BudProtocol.serial: bud.serial = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .controlCharacters) ?? "—"
            case BudProtocol.sounds: bud.sounds = BudProtocol.soundIDs(data)
            case BudProtocol.audio: bud.audio = data
            case BudProtocol.settings: bud.settings = data; if bud.battery == nil, data.count > 1 { bud.battery = Int(data[data.startIndex + 1]) }
            default: break
            }
        }
    }
    func peripheral(_ p: CBPeripheral, didWriteValueFor c: CBCharacteristic, error: Error?) {
        let id = p.identifier
        if c.uuid == BudProtocol.controlPoint {
            if diagnosticBud == id, diagnosticPhase == .awaitingResponse, let error {
                finishDiagnostic(id, message: "No se pudo enviar la consulta: \(error.localizedDescription)")
            }
            return // A successful BLE write is not the device's query response.
        }
        if c.uuid == BudProtocol.audio, let data = pendingAudio.removeValue(forKey: id), error != nil, c.properties.contains(.writeWithoutResponse) {
            p.writeValue(data, for: c, type: .withoutResponse)
            update(id) { $0.message = "Enviado sin respuesta; verifica el sonido" }
            return
        }
        update(id) { $0.message = error.map { "Escritura: \($0.localizedDescription)" } ?? "Escritura confirmada; verificando estado" }
        if error == nil, c.properties.contains(.read) { p.readValue(for: c) }
    }
}
