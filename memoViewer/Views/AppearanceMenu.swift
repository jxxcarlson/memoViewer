import SwiftUI

struct AppearanceMenu: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Menu {
            ForEach(Appearance.allCases, id: \.self) { option in
                Button {
                    state.appearance = option
                } label: {
                    if option == state.appearance {
                        Label(option.displayName, systemImage: "checkmark")
                    } else {
                        Text(option.displayName)
                    }
                }
            }
        } label: {
            Image(systemName: state.appearance.iconName)
        }
        .help("Appearance")
    }
}
