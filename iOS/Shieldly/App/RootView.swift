import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label(L("tab.home"), systemImage: "shield.lefthalf.filled") }
            NavigationStack { SafariProtectionView() }
                .tabItem { Label(L("tab.safari"), systemImage: "safari") }
            NavigationStack { FileCheckView() }
                .tabItem { Label(L("tab.files"), systemImage: "doc.text.magnifyingglass") }
            NavigationStack { HistoryView() }
                .tabItem { Label(L("tab.history"), systemImage: "clock") }
            NavigationStack { AccountView() }
                .tabItem { Label(L("tab.account"), systemImage: "person.crop.circle") }
        }
        .tint(Color("AccentColor"))
    }
}
