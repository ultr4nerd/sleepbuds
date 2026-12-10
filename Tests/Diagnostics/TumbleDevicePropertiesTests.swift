import Foundation
import XCTest
@testable import SleepbudsProtocol

final class TumbleDevicePropertiesTests: XCTestCase {
    // Invented numbers only; this is not a capture from an actual device.
    private let sample: [UInt8] = [0, 1, 3, 0, 128, 2, 0, 10, 0, 4, 0, 8, 16, 20]

    func testDecodesLittleEndianAndComputesByteCounts() throws {
        let value = try TumbleDeviceProperties.decode(Data(sample))
        XCTAssertEqual(value.bytesPerCluster, 32768)
        XCTAssertEqual(value.freeClusters, 2)
        XCTAssertEqual(value.totalClusters, 10)
        XCTAssertEqual(value.maxFileClusters, 4)
        XCTAssertEqual(value.freeBytes, 65536)
        XCTAssertEqual(value.totalBytes, 327680)
        XCTAssertEqual(value.maxFileBytes, 131072)
        XCTAssertEqual(value.maxPacketsPerBlock, 8)
        XCTAssertEqual(value.maxSounds, 16)
        XCTAssertEqual(value.maxBytesPerPacket, 20)
    }

    func testAllTruncatedLengthsAreRejected() {
        for length in 0..<14 {
            XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data(sample.prefix(length))), "length \(length)")
        }
    }

    func testRejectsUnrelatedResponsesAndDeviceErrors() {
        var bytes = sample
        bytes[1] = 2
        XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data(bytes))) {
            XCTAssertEqual($0 as? TumbleDeviceProperties.DecodeError, .unexpectedCommand(opcode: 2, module: 3))
        }
        bytes = sample; bytes[2] = 4
        XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data(bytes))) {
            XCTAssertEqual($0 as? TumbleDeviceProperties.DecodeError, .unexpectedCommand(opcode: 1, module: 4))
        }
        XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data([0x80, 1, 3]))) {
            XCTAssertEqual($0 as? TumbleDeviceProperties.DecodeError, .deviceError(status: 0x80))
        }
    }

    func testRejectsImpossibleCapacities() {
        var bytes = sample
        bytes[3] = 0; bytes[4] = 0
        XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data(bytes))) {
            XCTAssertEqual($0 as? TumbleDeviceProperties.DecodeError, .invalidCapacity)
        }
        bytes = sample; bytes[5] = 11
        XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data(bytes))) {
            XCTAssertEqual($0 as? TumbleDeviceProperties.DecodeError, .invalidCapacity)
        }
    }

    func testMaximumValuesDoNotOverflow() throws {
        let bytes: [UInt8] = [0, 1, 3, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]
        let result = try TumbleDeviceProperties.decode(Data(bytes))
        XCTAssertEqual(result.freeBytes, UInt64(65535) * 65535)
        XCTAssertEqual(result.maxFileBytes, UInt64(65535) * 65535)
    }

    func testAllowsBoundedFutureFieldsButRejectsOversizedMessages() throws {
        XCTAssertEqual(try TumbleDeviceProperties.decode(Data(sample + [1, 2])), try TumbleDeviceProperties.decode(Data(sample)))
        XCTAssertThrowsError(try TumbleDeviceProperties.decode(Data(sample + Array(repeating: 0, count: 243)))) {
            XCTAssertEqual($0 as? TumbleDeviceProperties.DecodeError, .oversizedResponse(actual: 257))
        }
    }

    func testAcceptsEmptyStorageAndDataSlices() throws {
        var bytes = sample; bytes[5] = 0; bytes[6] = 0
        let wrapped = Data([9, 9] + bytes)
        XCTAssertEqual(try TumbleDeviceProperties.decode(wrapped.dropFirst(2)).freeBytes, 0)
    }
}
