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
}

final class SleepbudsBluetooth: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var buds: [Bud] = []
    @Published var status = "Iniciando Bluetooth…"
    @Published var scanning = false
    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var characteristics: [UUID: [CBUUID: CBCharacteristic]] = [:]
    private var pendingAudio: [UUID: Data] = [:]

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
        characteristics[p.identifier] = nil; pendingAudio[p.identifier] = nil
        update(p.identifier) { $0.connected = false; $0.message = error?.localizedDescription ?? "Desconectado" }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        if let error { update(p.identifier) { $0.message = error.localizedDescription }; return }
        for service in p.services ?? [] { p.discoverCharacteristics(nil, for: service) }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error { update(p.identifier) { $0.message = error.localizedDescription }; return }
        for c in service.characteristics ?? [] where BudProtocol.readable.contains(c.uuid) {
            characteristics[p.identifier, default: [:]][c.uuid] = c
            if c.properties.contains(.read) { p.readValue(for: c) }
            if c.properties.contains(.notify) { p.setNotifyValue(true, for: c) }
        }
        update(p.identifier) { $0.message = "Servicios descubiertos" }
    }
    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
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
        if c.uuid == BudProtocol.audio, let data = pendingAudio.removeValue(forKey: id), error != nil, c.properties.contains(.writeWithoutResponse) {
            p.writeValue(data, for: c, type: .withoutResponse)
            update(id) { $0.message = "Enviado sin respuesta; verifica el sonido" }
            return
        }
        update(id) { $0.message = error.map { "Escritura: \($0.localizedDescription)" } ?? "Escritura confirmada; verificando estado" }
        if error == nil, c.properties.contains(.read) { p.readValue(for: c) }
    }
}
