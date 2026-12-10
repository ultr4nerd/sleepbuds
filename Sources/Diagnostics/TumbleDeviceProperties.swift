import Foundation

/// Experimental decoder for a candidate TUMBLE QUERY_DEVICE response.
/// This type never communicates with a device; its layout is not verified on hardware.
struct TumbleDeviceProperties: Equatable {
    let bytesPerCluster: UInt16
    let freeClusters: UInt16
    let totalClusters: UInt16
    let maxFileClusters: UInt16
    let maxPacketsPerBlock: UInt8
    let maxSounds: UInt8
    let maxBytesPerPacket: UInt8

    var freeBytes: UInt64 { UInt64(bytesPerCluster) * UInt64(freeClusters) }
    var totalBytes: UInt64 { UInt64(bytesPerCluster) * UInt64(totalClusters) }
    var maxFileBytes: UInt64 { UInt64(bytesPerCluster) * UInt64(maxFileClusters) }

    enum DecodeError: Error, Equatable {
        case truncatedHeader
        case unexpectedCommand(opcode: UInt8, module: UInt8)
        case deviceError(status: UInt8)
        case truncatedPayload(actual: Int)
        case oversizedResponse(actual: Int)
        case invalidCapacity
    }

    /// Expected candidate frame: status, opcode, module, followed by 11+ payload bytes.
    /// Extra payload bytes are ignored, subject to the length cap. No request is sent.
    static func decode(_ response: Data) throws -> Self {
        let bytes = [UInt8](response)
        guard bytes.count >= 3 else { throw DecodeError.truncatedHeader }
        guard bytes.count <= 256 else { throw DecodeError.oversizedResponse(actual: bytes.count) }
        guard bytes[1] == 0x01, bytes[2] == 0x03 else {
            throw DecodeError.unexpectedCommand(opcode: bytes[1], module: bytes[2])
        }
        guard bytes[0] == 0 else { throw DecodeError.deviceError(status: bytes[0]) }
        guard bytes.count >= 14 else { throw DecodeError.truncatedPayload(actual: bytes.count - 3) }
        func u16(_ offset: Int) -> UInt16 {
            UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
        }
        let clusterSize = u16(3)
        let free = u16(5)
        let total = u16(7)
        guard clusterSize > 0, free <= total else { throw DecodeError.invalidCapacity }
        return Self(bytesPerCluster: clusterSize, freeClusters: free, totalClusters: total,
                    maxFileClusters: u16(9), maxPacketsPerBlock: bytes[11],
                    maxSounds: bytes[12], maxBytesPerPacket: bytes[13])
    }
}
