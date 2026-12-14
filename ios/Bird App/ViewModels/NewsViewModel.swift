//  Bird
import Foundation
import Combine

@MainActor
class NewsViewModel: ObservableObject {
    @Published var articles: [Article] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var redditPosts: [RedditPost] = []
    @Published var selectedFeed: FeedOption = .articles
    
    
    func fetchNewsArticles() {
        Task { @MainActor in
            isLoading = true
            errorMessage = nil

            do {
                let response = try await APIService.shared.fetchNewsArticles()
                Log.debug(.news, "Fetched \(response.count) articles")

                if response.isEmpty {
                    errorMessage = "No articles found"
                    articles = []
                } else {
                    articles = response
                }
            } catch {
                Log.error(.news, "Failed to fetch articles: \(error.localizedDescription)")
                errorMessage = error.localizedDescription
                articles = []
            }

            isLoading = false
        }
    }
    
    func fetchRedditPosts() {
        Task { @MainActor in
            isLoading = true
            errorMessage = nil

            do {
                let response = try await APIService.shared.fetchRedditPosts()
                Log.debug(.news, "Fetched \(response.count) reddit posts")

                if response.isEmpty {
                    errorMessage = "No reddit posts found"
                    redditPosts = []
                } else {
                    redditPosts = response
                }
            } catch {
                Log.error(.news, "Failed to fetch reddit posts: \(error.localizedDescription)")
                errorMessage = error.localizedDescription
                redditPosts = []
            }

            isLoading = false
        }
    }
}
