import SwiftUI

// MARK: - FeedOption
enum FeedOption: CaseIterable {
    case articles
    case reddit

    var title: String {
        switch self {
        case .reddit:    return "r/nba"
        case .articles:  return "Articles"
        }
    }
}

// MARK: - NewsFeedView

struct NewsFeedView: View {
    @StateObject private var viewModel = NewsViewModel()

    @State private var selectedPostURL: SafariURL?

    @State private var headerHeight: CGFloat = 180  // Starting (expanded) height
    private let maxHeight: CGFloat = 180            // Adjust as desired
    private let minHeight: CGFloat = 100              // Adjust as desired

    @Namespace private var tabAnimation
    /// Edge the incoming feed slides in from.
    @State private var slideEdge: Edge = .trailing
    
    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                // Use a hidden GeometryReader to measure how far we’ve scrolled
                GeometryReader { geo in
                    let offset = geo.frame(in: .named("scroll")).minY
                    Color.clear
                        .onAppear {
                            updateHeaderHeight(with: offset)
                        }
                        .onChange(of: offset) { oldValue, newValue in
                            updateHeaderHeight(with: newValue)
                        }
                }
                .frame(height: 0)
                
                // B) The actual feed content below the header
                VStack(spacing: 0) {
                    if viewModel.isLoading {
                        ProgressView("Fetching Data...")
                            .progressViewStyle(CircularProgressViewStyle())
                            .padding()
                        
                    } else if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .padding()
                        
                    } else {
                        // Show Reddit or Articles based on selected feed
                        switch viewModel.selectedFeed {
                        case .reddit:
                            if viewModel.redditPosts.isEmpty {
                                Text("No Reddit posts available.")
                                    .foregroundColor(.secondary)
                                    .padding()
                            } else {
                                LazyVStack(spacing: 0) {
                                    ForEach(viewModel.redditPosts) { post in
                                        RedditPostCell(post: post)
                                            .contentShape(Rectangle())
                                            .onTapGesture {
                                                if let url = URL(string: "https://www.reddit.com\(post.permalink)") {
                                                    selectedPostURL = SafariURL(url: url)
                                                }
                                            }
                                        Color.black
                                            .frame(height: 8)
                                    }
                                }
                            }
                        case .articles:
                            if viewModel.articles.isEmpty {
                                Text("No articles available.")
                                    .foregroundColor(.secondary)
                                    .padding()
                            } else {
                                LazyVStack(spacing: 0) {
                                    if let featuredArticle = viewModel.articles.first(where: { $0.isFeatured }) {
                                        FeaturedNewsCell(article: featuredArticle)
                                            .padding(.horizontal, 16)
                                            .contentShape(Rectangle())
                                            .onTapGesture {
                                                if let url = URL(string: featuredArticle.link) {
                                                    selectedPostURL = SafariURL(url: url)
                                                }
                                            }
                                            .padding(.bottom, 8)
                                    }

                                    ForEach(viewModel.articles.filter { !$0.isFeatured }) { article in
                                        NewsCell(article: article)
                                            .padding(.horizontal, 16)
                                            .contentShape(Rectangle())
                                            .onTapGesture {
                                                if let url = URL(string: article.link) {
                                                    selectedPostURL = SafariURL(url: url)
                                                }
                                            }

                                    }
                                }
                            }
                            

                        }
                    }
                    
                }
                // Fresh identity per feed so a change is a directional slide.
                .id(viewModel.selectedFeed)
                .transition(.asymmetric(
                    insertion: .move(edge: slideEdge).combined(with: .opacity),
                    removal: .move(edge: slideEdge == .trailing ? .leading : .trailing).combined(with: .opacity)
                ))
                .padding(.top, headerHeight) // push content below the header
            }
            .coordinateSpace(name: "scroll")
            // Simultaneous so vertical scrolling is never blocked.
            .simultaneousGesture(feedSwipe)
            
            // C) The collapsible header pinned at the top
            collapsibleHeader
                .frame(height: headerHeight)
                .frame(maxWidth: .infinity)
                .animation(.easeInOut(duration: 0.2), value: headerHeight)
        }
        .ignoresSafeArea(edges: .top) // Extend header background to top corners
        
        .sheet(item: $selectedPostURL) { safariURL in
            SafariView(url: safariURL.url)
        }
        
        .onAppear {
            if viewModel.selectedFeed == .articles {
                viewModel.fetchNewsArticles()
            } else {
                viewModel.fetchRedditPosts()
            }
        }
        
        // F) If the user changes the feed, fetch data if needed
        .onChange(of: viewModel.selectedFeed) { _, newValue in
            switch newValue {
            case .reddit:
                if viewModel.redditPosts.isEmpty {
                    viewModel.fetchRedditPosts()
                }
            case .articles:
                if viewModel.articles.isEmpty {
                    viewModel.fetchNewsArticles()
                }
            }
        }
    }

    /// A decisive horizontal swipe moves to the neighbouring feed.
    private var feedSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let feeds = FeedOption.allCases
                guard let current = feeds.firstIndex(of: viewModel.selectedFeed) else { return }

                var destination = current
                if value.velocity.width < -100 || value.translation.width < -80 {
                    destination = min(current + 1, feeds.count - 1)
                } else if value.velocity.width > 100 || value.translation.width > 80 {
                    destination = max(current - 1, 0)
                }
                guard destination != current else { return }
                selectFeed(feeds[destination])
            }
    }

    /// Single entry point for feed changes (taps and swipes): picks the slide
    /// direction from the tab order, then animates the switch.
    private func selectFeed(_ feed: FeedOption) {
        guard feed != viewModel.selectedFeed else { return }
        let feeds = FeedOption.allCases
        if let from = feeds.firstIndex(of: viewModel.selectedFeed),
           let to = feeds.firstIndex(of: feed) {
            slideEdge = to > from ? .trailing : .leading
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            viewModel.selectedFeed = feed
        }
    }
}

// MARK: - Collapsible Header

extension NewsFeedView {
    private var collapsibleHeader: some View {
        let fraction = collapseFraction

        return ZStack(alignment: .bottom) {
            // Expanded, the header wears the same surface as the cells; real
            // frosted glass fades in over it as the header collapses and
            // content slides underneath.
            ZStack {
                Color.white.opacity(0.06)

                GlassHeaderBackground(fogProgress: 1)
                    .opacity(1 - fraction)
            }

            // Bottom-aligned: expanded title + tab bar (fades out on scroll)
            VStack(spacing: 0) {
                Spacer()

                HStack {
                    Text("News")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)

                    Spacer()
                }
                .padding(.leading, 20)
                .padding(.bottom, 16)
                .opacity(fraction)

                HStack(spacing: 28) {
                    ForEach(FeedOption.allCases, id: \.self) { feed in
                        ZStack {
                            Text(feed.title)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(viewModel.selectedFeed == feed ? .white : .white.opacity(0.6))
                                .lineLimit(1)
                        }
                        .frame(height: 48)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectFeed(feed)
                        }
                        .overlay(alignment: .bottom) {
                            if viewModel.selectedFeed == feed {
                                Capsule()
                                    .fill(Color("AccentColor"))
                                    .frame(width: 50, height: 3.5)
                                    .matchedGeometryEffect(id: "feedIndicator", in: tabAnimation)
                            }
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .frame(height: 48)
            }

        }
    }
}

// MARK: - Collapsing Logic

extension NewsFeedView {
    private func updateHeaderHeight(with offset: CGFloat) {
        let scrollUpAmount = -offset
        let proposed = maxHeight - scrollUpAmount
        let clamped = max(minHeight, min(maxHeight, proposed))
        
        if abs(clamped - headerHeight) > 0.5 {
            headerHeight = clamped
        }
    }
    
    private var collapseFraction: CGFloat {
        let range = maxHeight - minHeight
        guard range > 0 else { return 0 }
        let normalized = (headerHeight - minHeight) / range
        return max(0, min(1, normalized))
    }
}
