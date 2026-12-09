import Foundation
import KeptCore

enum KeyMaker {
    static func newKey() -> Data { Sealer.newKeyData() }
}
