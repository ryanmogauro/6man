import Foundation
import SwiftUI

private struct ViewHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct NewsCell: View {
    let article: Article

    // Measure the title to dynamically collapse top padding
    @State private var titleHeight: CGFloat = 0

    private let cellHeight: CGFloat = 80
    private let defaultTopInset: CGFloat = 8       // how much lower the title starts by default
    private let reservedBottom: CGFloat = 24       // space we keep for source/time row

    private var effectiveTopInset: CGFloat {
        // Allow the title to "eat into" the top inset as it gets taller,
        // but never go negative.
        let usableForTitle = cellHeight - reservedBottom
        let neededWithDefault = titleHeight + defaultTopInset
        let overflow = max(0, neededWithDefault - usableForTitle)
        return max(0, defaultTopInset - overflow)
    }
    
    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: article.imageURL ?? "")) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .overlay(
                        Image(systemName: "photo")
                            .foregroundColor(.gray)
                    )
            }
            .frame(width: 120, height: cellHeight)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            
            ZStack(alignment: .bottomLeading) {
                // Title area (anchored to top; top inset collapses if title is long)
                VStack(alignment: .leading, spacing: 0) {
                    Text(article.title)
                        .font(.system(size: 14, weight: .semibold, design: .default))
                        .foregroundColor(.primary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, effectiveTopInset)
                        .padding(.trailing, 4)
                        .background(
                            GeometryReader { g in
                                Color.clear
                                    .preference(key: ViewHeightKey.self, value: g.size.height)
                            }
                        )
                    Spacer(minLength: 0)
                }
                .padding(.bottom, reservedBottom) // keep clear room for the bottom row
                
                HStack(spacing: 2) {
                    // Different sizes for different publishers to appear visually consistent
                    let logoSize: CGFloat = {
                        switch article.source {
                        case "ESPN": return 25
                        case "The Ringer": return 13
                        case "CBS Sports": return 50
                        default: return 44
                        }
                    }()

                    let logoOffset: CGFloat = {
                        switch article.source {
                        case "ESPN": return 4
                        case "The Ringer": return 0
                        case "CBS Sports": return 14
                        default: return 4
                        }
                    }()

                    Image("\(article.source)Logo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: logoSize, height: logoSize)
                        .clipShape(RoundedRectangle(cornerRadius: 2))
                        .offset(y: logoOffset)

                    Text(" -")
                        .font(.system(size: 10, weight: .light))
                        .foregroundColor(.secondary)
                        .offset(y: logoOffset)

                    Text(article.publishedAt.timeAgoString())
                        .font(.system(size: 10, weight: .light))
                        .foregroundColor(.secondary)
                        .offset(y: logoOffset)

                    Spacer()
                }
            }
            .frame(height: cellHeight) // Match the image height exactly
            .onPreferenceChange(ViewHeightKey.self) { titleHeight = $0 }
        }
        .padding(.vertical, 8)
    }
}
