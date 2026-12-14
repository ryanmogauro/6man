import SwiftUI

struct TabBarView: View {
    init() {
        configureTabBarAppearance()
        configureNavigationBarAppearance()
    }
    
    private func configureTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(named: "CellBackground")
        appearance.shadowColor = UIColor.white.withAlphaComponent(0.05)
        
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
        UITabBar.appearance().unselectedItemTintColor = UIColor(named: "SecondaryTextColor")
    }
    
    private func configureNavigationBarAppearance() {
        let backButtonAppearance = UIBarButtonItemAppearance(style: .plain)
        backButtonAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.clear]
        
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        appearance.shadowColor = .clear
        appearance.backgroundEffect = nil
        appearance.backButtonAppearance = backButtonAppearance
        appearance.setBackIndicatorImage(
            UIImage(systemName: "chevron.left"),
            transitionMaskImage: UIImage(systemName: "chevron.left")
        )
        
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().tintColor = .white
    }
    
    var body: some View {
        TabView {
            GamesView()
                .tabItem {
                    Image(systemName: "sportscourt")
                    Text("Games")
                }
            
            NewsFeedView()
                .tabItem {
                    Image(systemName: "newspaper")
                    Text("News")
                }
            
            NavigationView {
                StandingsView()
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .tabItem {
                Image(systemName: "list.number")
                Text("Standings")
            }

            NavigationView {
                StatsView()
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .tabItem {
                Image(systemName: "chart.bar")
                Text("Stats")
            }

            NavigationView {
                MoreView()
            }
            .navigationViewStyle(StackNavigationViewStyle())
            .tabItem {
                Image(systemName: "ellipsis")
                Text("More")
            }
        }
        .modifier(TabBarOnlyModifier())
        .accentColor(Color("AccentColor"))
    }
}

// Conditional modifier for iOS 18+
struct TabBarOnlyModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.tabViewStyle(.tabBarOnly)
        } else {
            content
        }
    }
}

// MARK: - More tab

/// Custom "More" hub. Lists overflow destinations as FotMob-style cards,
/// each pushing its destination onto the tab's navigation stack.
struct MoreView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("More")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                VStack(spacing: 14) {
                    NavigationLink {
                        PlayoffsTab()
                    } label: {
                        MoreRow(title: "Playoffs", icon: "trophy")
                    }

                    NavigationLink {
                        DraftView()
                    } label: {
                        MoreRow(title: "Draft", icon: "list.bullet.clipboard")
                    }

                    NavigationLink {
                        TeamView(teamID: 1610612738)
                    } label: {
                        MoreRow(title: "Teams", icon: "person.3")
                    }

                    NavigationLink {
                        ComparePlayersView()
                    } label: {
                        MoreRow(title: "Compare Players", icon: "person.2")
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 100)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A single FotMob-style row: rounded card with a subtle leading icon and label.
private struct MoreRow: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .regular))
                .foregroundColor(.gray)
                .frame(width: 24)

            Text(title)
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 17)
        .background(Color("CellBackground"))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))
    }
}
