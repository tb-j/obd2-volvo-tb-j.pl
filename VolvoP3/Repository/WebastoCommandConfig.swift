import Foundation

struct WebastoCommandConfig: Codable, Equatable {
    var header = "7E3"
    var statusDid = "04 01"
    var batterySocDid: String? = "40 28"
}
