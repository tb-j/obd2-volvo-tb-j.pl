import CoreBluetooth

struct STNCommand {
    var payload: String
    var endMarker: Character = ">"
    var timeoutMs: UInt64 = 1500
    var writeType: CBCharacteristicWriteType = .withoutResponse
}
