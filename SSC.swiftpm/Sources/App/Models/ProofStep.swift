import Foundation
import ProofEngine

struct ProofStep: Identifiable {
    let id = UUID()
    let index: Int
    let block: ProofBlock
    let result: BlockResult
    let displayText: String
    var isHidden: Bool = false
    var subtitleText: String? = nil
}
