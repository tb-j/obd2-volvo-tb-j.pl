import Foundation

struct CanFrame {
    let header: String
    let bytes: [UInt8]
    let raw: String

    var dataHex: String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

enum CanFrameParser {
    static func parseLine(_ line: String) -> CanFrame? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != ">" else { return nil }

        // Format 1: space-separated frame, e.g. "7E8 03 41 05 67"
        let tokens = trimmed.split(separator: " ")
        if tokens.count >= 2 {
            let header = String(tokens[0])
            guard header.count == 3, header.allSatisfy(\.isHexDigit) else {
                return nil
            }
            let bytes = tokens.dropFirst()
                .filter { $0.count == 2 && $0.allSatisfy(\.isHexDigit) }
                .compactMap { UInt8($0, radix: 16) }
            guard !bytes.isEmpty else { return nil }
            return CanFrame(header: header.uppercased(), bytes: bytes, raw: trimmed)
        }

        // Format 2: frame without spaces (ATS0), e.g. "7E803410567"
        // 3-character header + byte pairs.
        guard trimmed.count >= 5, trimmed.count % 2 == 1 else { return nil }
        let header = String(trimmed.prefix(3))
        guard header.allSatisfy(\.isHexDigit) else { return nil }

        let body = trimmed.dropFirst(3)
        var bytes: [UInt8] = []
        var cursor = body.startIndex
        while cursor < body.endIndex {
            let next = body.index(cursor, offsetBy: 2)
            guard let byte = UInt8(body[cursor..<next], radix: 16) else { return nil }
            bytes.append(byte)
            cursor = next
        }
        guard !bytes.isEmpty else { return nil }
        return CanFrame(header: header.uppercased(), bytes: bytes, raw: trimmed)
    }

    static func parseAll(_ text: String) -> [CanFrame] {
        text.components(separatedBy: .newlines).compactMap(parseLine)
    }
}
