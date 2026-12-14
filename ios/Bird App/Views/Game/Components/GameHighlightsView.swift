// MARK: - Game Highlights View
import SwiftUI
import YouTubePlayerKit

struct GameHighlightsView: View {
    let youtubeID: String
    @State private var thumbnailImage: UIImage?
    @State private var isLoading = true
    @State private var showFullscreenPlayer = false
    @State private var loadTask: Task<Void, Never>?
    
    var body: some View {
        Button {
            showFullscreenPlayer = true
        } label: {
            ZStack(alignment: .topLeading) {
                if let image = thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(16/9, contentMode: .fit)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .aspectRatio(16/9, contentMode: .fit)
                        .overlay {
                            if isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Thumbnail unavailable")
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                }

                LinearGradient(
                    colors: [.black.opacity(0.6), .clear],
                    startPoint: .top,
                    endPoint: .center
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Official highlights")
                        .font(.callout)
                        .fontWeight(.medium)
                    Text("www.youtube.com")
                        .font(.caption)
                        .tint(.white)
                }
                .foregroundColor(.white)
                .padding(16)

                if thumbnailImage != nil {
                    ZStack {
                        Circle()
                            .fill(Color.gray.opacity(0.7))
                            .frame(width: 60, height: 60)
                        Image(systemName: "play.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.black)
                            .offset(x: 2)
                    }
                    .shadow(color: .white.opacity(0.3), radius: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .onAppear {
            loadTask = Task {
                await loadThumbnail()
            }
        }
        .onDisappear {
            loadTask?.cancel()
        }
        .fullScreenCover(isPresented: $showFullscreenPlayer) {
            FullscreenVideoPlayer(youtubeID: youtubeID, isPresented: $showFullscreenPlayer)
        }
    }
    
    private func loadThumbnail() async {
        guard !Task.isCancelled else { return }
        isLoading = true
        
        let resolutions: [(YouTubeVideoThumbnail.Resolution, String)] = [
            (.maximum, "maxresdefault.jpg"),
            (.standard, "sddefault.jpg"),
            (.high, "hqdefault.jpg"),
            (.medium, "mqdefault.jpg")
        ]
        
        for (resolution, filename) in resolutions {
            guard !Task.isCancelled else {
                await MainActor.run { isLoading = false }
                return
            }
            
            let urlString = "https://img.youtube.com/vi/\(youtubeID)/\(filename)"
            guard let url = URL(string: urlString) else { continue }
            
            do {
                Log.debug(.games, "Trying thumbnail: \(urlString)")
                let (data, response) = try await URLSession.shared.data(from: url)
                
                if let httpResponse = response as? HTTPURLResponse {
                    Log.debug(.games, "Thumbnail response: \(httpResponse.statusCode)")
                    guard httpResponse.statusCode == 200 else { continue }
                }
                
                guard !Task.isCancelled else {
                    await MainActor.run { isLoading = false }
                    return
                }
                
                if let image = UIImage(data: data) {
                    Log.debug(.games, "Loaded thumbnail \(image.size.width)x\(image.size.height)")
                    
                    await MainActor.run {
                        self.thumbnailImage = image
                        self.isLoading = false
                    }
                    return
                } else {
                    Log.error(.games, "Could not decode thumbnail image data")
                }
            } catch {
                Log.error(.games, "Thumbnail request failed: \(error.localizedDescription)")
                continue
            }
        }
        
        await MainActor.run {
            isLoading = false
        }
    }
}
struct FullscreenVideoPlayer: View {
    let youtubeID: String
    @Binding var isPresented: Bool
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            YouTubePlayerView(
                YouTubePlayer(
                    source: .video(id: youtubeID),
                    parameters: .init(
                        autoPlay: true,
                        showControls: true,
                        showFullscreenButton: true
                    ),
                    configuration: .init(
                        fullscreenMode: .system,
                        allowsInlineMediaPlayback: true
                    )
                )
            )
            .ignoresSafeArea()
            
            Button {
                isPresented = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.3), radius: 4)
            }
            .padding(16)
        }
        .background(Color.black)
    }
}
