import Foundation
import CryptoKit
import Security

enum OAUtils {
    static func sha1Hex(_ s: String) -> String {
        let digest = Insecure.SHA1.hash(data: Data(s.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func jsonQuote(_ s: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [s], options: [])) ?? Data("\"\"".utf8)
        var text = String(data: data, encoding: .utf8) ?? "\"\""
        if text.hasPrefix("[") && text.hasSuffix("]") {
            text = String(text.dropFirst().dropLast())
        }
        return text
    }

    static func str(_ dict: [String: Any], _ key: String) -> String {
        guard let v = dict[key], !(v is NSNull) else { return "" }
        if v is String { return v as! String }
        if v is Bool { return (v as! Bool) ? "true" : "false" }
        if v is NSNumber { return String(describing: v) }
        return String(describing: v)
    }

    static func urlEncode(_ s: String) -> String {
        var out = ""
        for b in s.utf8 {
            if (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || (b >= 48 && b <= 57)
                || b == 45 || b == 95 || b == 46 || b == 42 {
                out.append(Character(UnicodeScalar(b)))
            } else if b == 32 {
                out.append("+")
            } else {
                out += String(format: "%%%02X", b)
            }
        }
        return out
    }

    static func urlDecode(_ s: String) -> String {
        let plus = s.replacingOccurrences(of: "+", with: " ")
        if let decoded = plus.removingPercentEncoding { return decoded }
        return plus
    }

    private struct ASN1 {
        let tag: UInt8
        let body: Data
        let end: Int
    }

    private static func tlv(_ d: Data, _ off: Int) throws -> ASN1 {
        guard off + 2 <= d.count else { throw NSError(domain: "OA", code: -1, userInfo: [NSLocalizedDescriptionKey: "ASN.1 数据过短"]) }
        let tag = d[off]
        var p = off + 1
        var len = Int(d[p]); p += 1
        if (len & 0x80) != 0 {
            let n = len & 0x7f
            guard n > 0, n <= 4, p + n <= d.count else { throw NSError(domain: "OA", code: -1, userInfo: nil) }
            len = 0
            for _ in 0..<n {
                len = (len << 8) | Int(d[p]); p += 1
            }
        }
        guard p + len <= d.count else { throw NSError(domain: "OA", code: -1, userInfo: nil) }
        return ASN1(tag: tag, body: d[p..<(p + len)], end: p + len)
    }

    private static func derInteger(_ raw: Data) -> Data {
        var v = raw
        while v.count > 1 && v[v.startIndex] == 0 { v = v.dropFirst() }
        var out = Data([0x02])
        if let first = v.first, (first & 0x80) != 0 { out.append(0x00) }
        out.append(contentsOf: v)
        return out
    }

    /// 与 Android Utils.rsaEncrypt 等价：兼容 X.509 (BEGIN PUBLIC KEY) 与 PKCS#1 (BEGIN RSA PUBLIC KEY)
    static func rsaEncrypt(pem: String, plain: String) throws -> String {
        let clean = pem
            .replacingOccurrences(of: "-----BEGIN PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----END PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----BEGIN RSA PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----END RSA PUBLIC KEY-----", with: "")
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        guard let der = Data(base64Encoded: clean) else {
            throw NSError(domain: "OA", code: -2, userInfo: [NSLocalizedDescriptionKey: "公钥 Base64 无效"])
        }
        let seq = try tlv(der, 0)
        guard seq.tag == 0x30 else { throw NSError(domain: "OA", code: -3, userInfo: nil) }
        let modData: Data
        let expData: Data
        if pem.contains("BEGIN RSA PUBLIC KEY") {
            let m = try tlv(seq.body, 0)
            let e = try tlv(seq.body, m.end)
            modData = m.body; expData = e.body
        } else {
            let alg = try tlv(seq.body, 0)
            let bit = try tlv(seq.body, alg.end)
            guard bit.tag == 0x03, !bit.body.isEmpty else { throw NSError(domain: "OA", code: -4, userInfo: nil) }
            let inner = Data(bit.body.dropFirst())
            let rsaSeq = try tlv(inner, 0)
            guard rsaSeq.tag == 0x30 else { throw NSError(domain: "OA", code: -5, userInfo: nil) }
            let m = try tlv(rsaSeq.body, 0)
            let e = try tlv(rsaSeq.body, m.end)
            modData = m.body; expData = e.body
        }
        let content = derInteger(modData) + derInteger(expData)
        var lenBytes: [UInt8]
        if content.count < 128 {
            lenBytes = [UInt8(content.count)]
        } else {
            var tmp: [UInt8] = []
            var n = content.count
            while n > 0 { tmp.insert(UInt8(n & 0xff), at: 0); n >>= 8 }
            lenBytes = [UInt8(0x80 | tmp.count)] + tmp
        }
        let pkcs1 = Data([0x30] + lenBytes) + content
        let attrs: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPublic
        ]
        var err: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(pkcs1 as CFData, attrs as CFDictionary, &err) else {
            throw NSError(domain: "OA", code: -6, userInfo: [NSLocalizedDescriptionKey: "无法创建 RSA 公钥"])
        }
        let plainData = Data(plain.utf8)
        guard let cipher = SecKeyEncrypt(key, .rsaEncryptionPKCS1, plainData as CFData, plainData.count, &err) else {
            throw NSError(domain: "OA", code: -7, userInfo: [NSLocalizedDescriptionKey: "RSA 加密失败"])
        }
        return (cipher as Data).base64EncodedString()
    }
}
