import Foundation

struct RedditPost: Codable, Identifiable {
    let id: String
    let title: String
    let author: String
    let permalink: String
    let urlOverriddenByDest: String?
    let thumbnail: String?
    let createdUtc: Double
    let numComments: Int
    let ups: Int
    let selftext: String?
    let imageUrl: String?   // <- highest-res chosen by server

    enum CodingKeys: String, CodingKey {
        case id, title, author, permalink, thumbnail, ups, selftext
        case urlOverriddenByDest = "url_overridden_by_dest"
        case createdUtc = "created_utc"
        case numComments = "num_comments"
        case imageUrl = "image_url"
    }
}

struct PreviewImage: Codable {
    let resolutions: [Resolution]
    let source_height: Int
    let source_url: String
    let source_width: Int
}

struct Resolution: Codable {
    let height: Int
    let width: Int
    let url: String
}

struct SafariURL: Identifiable {
    let id = UUID()
    let url: URL
}
