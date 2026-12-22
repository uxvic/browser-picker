import SwiftUI

/// How the browsers are arranged in the picker.
enum PickerLayout: String, CaseIterable, Identifiable {
    case horizontal, vertical, curved, dial
    var id: String { rawValue }
    var label: String {
        switch self {
        case .horizontal: return "Horizontal"
        case .vertical: return "Vertical"
        case .curved: return "Curved"
        case .dial: return "Dial"
        }
    }
}

/// App-wide user preferences (small, local).
final class Preferences: ObservableObject {
    static let shared = Preferences()

    @Published var pickerLayout: PickerLayout {
        didSet { defaults.set(pickerLayout.rawValue, forKey: layoutKey) }
    }

    private let defaults = UserDefaults.standard
    private let layoutKey = "pickerLayout"

    private init() {
        let raw = defaults.string(forKey: layoutKey) ?? PickerLayout.horizontal.rawValue
        pickerLayout = PickerLayout(rawValue: raw) ?? .horizontal
    }
}
