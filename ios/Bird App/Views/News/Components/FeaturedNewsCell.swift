import SwiftUI

struct FeaturedNewsCell: View {
    let article: Article

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AsyncImage(url: URL(string: article.imageURL)) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: UIScreen.main.bounds.width - 32, height: 200)
                    .clipped()
            } placeholder: {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: 200)
                    .overlay(
                        Image(systemName: "photo")
                            .foregroundColor(.gray)
                    )
            }
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.bottom, 10)

            Text(article.title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .padding(.bottom, 4)

            HStack(spacing: 4) {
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
                    .font(.system(size: 11, weight: .light))
                    .foregroundColor(.secondary)
                    .offset(y: logoOffset)

                Text(article.publishedAt.timeAgoString())
                    .font(.system(size: 11, weight: .light))
                    .foregroundColor(.secondary)
                    .offset(y: logoOffset)

                Spacer()
            }
        }
        .padding(.vertical, 8)
    }
}
