import Foundation

struct Article: Codable, Identifiable {
    let id: Int
    let title: String
    let link: String
    let source: String
    let publishedAt: String
    let imageURL: String
    let isFeatured: Bool
    
    enum CodingKeys: String, CodingKey {
        case id
        case title
        case link
        case source
        case publishedAt = "published_at"
        case imageURL = "image_url"
        case isFeatured = "is_featured"
    }
}

extension Date {
    func timeAgo() -> String {
        let now = Date()
        let timeInterval = now.timeIntervalSince(self)
        
        let minutes = Int(timeInterval / 60)
        let hours = Int(timeInterval / 3600)
        let days = Int(timeInterval / 86400)
        let weeks = Int(timeInterval / 604800)
        
        if weeks > 0 {
            return "\(weeks)w"
        } else if days > 0 {
            return "\(days)d"
        } else if hours > 0 {
            return "\(hours)h"
        } else if minutes > 0 {
            return "\(minutes)m"
        } else {
            return "now"
        }
    }
}

extension String {
    func toDate() -> Date? {
        let formatter = DateFormatter()
        // Try multiple date formats since publishedAt is a string
        let formats = [
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm:ss-HH:mm"
        ]
        
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: self) {
                return date
            }
        }
        return nil
    }
    
    func timeAgoString() -> String {
        guard let date = self.toDate() else {
            return "now"
        }
        return date.timeAgo()
    }
}
