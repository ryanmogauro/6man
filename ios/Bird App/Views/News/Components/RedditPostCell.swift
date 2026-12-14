import SwiftUI
import Kingfisher

struct RedditPostCell: View {
    let post: RedditPost

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            // Conditionally render the image stack only if there's a preview URL
            if let urlString = post.imageUrl,           // unwrap the optional String
               let imageURL  = URL(string: urlString){
                KFImage(imageURL)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 120, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Image("rnbaLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 120, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            
            Text(post.title)
                .font(.system(size: 14, weight: .semibold, design: .default))
                .foregroundColor(.primary)
                // Short posts stay image-height; longer ones grow, up to six
                // lines, then tail-truncate.
                .lineLimit(6)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        // Remove or customize the overall cell background if desired
        // .background(Color(.systemBackground)) // or .clear, etc.
    }
    
}
