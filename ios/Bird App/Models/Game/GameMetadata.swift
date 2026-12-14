struct GameMetadata: Decodable{
    let attendance: Int32?
    let nationalNetwork: String?
    let dateString: String?
    let referees: String?
    let arenaName: String?
    let city: String?
    let state: String?
    let capacity: Int32?
    let yearOpened: Int32?
    let yearClosed: Int32?
    let address: String?
    let highlightLink: String?

    enum CodingKeys: String, CodingKey {
        case attendance
        case nationalNetwork = "national_network"
        case dateString = "date_string"
        case referees
        case arenaName = "arena_name"
        case city = "arena_city"
        case state = "arena_state"
        case capacity = "arena_capacity"
        case yearOpened = "year_opened"
        case yearClosed = "year_closed"
        case address
        case highlightLink = "highlight_link"
    }
}
