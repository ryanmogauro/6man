import Foundation

struct Shot: Codable, Identifiable {
    var id: UUID = UUID()
    let period: Int
    let minutesRemaining: Int
    let secondsRemaining: Int
    let shotDistance: Double
    let locX: Double
    let locY: Double
    let shotMadeFlag: Int

    var made: Bool {
        shotMadeFlag == 1
    }

    enum CodingKeys: String, CodingKey {
        case period
        case minutesRemaining = "minutes_remaining"
        case secondsRemaining = "seconds_remaining"
        case shotDistance = "shot_distance"
        case locX = "loc_x"
        case locY = "loc_y"
        case shotMadeFlag = "shot_made_flag"
    }
}
