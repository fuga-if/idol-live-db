import SwiftUI

/// 公演 (その日) から開く入口。中身は公演の画面 (`ShowPageView`) で、その日を選んだ状態で開く。
///
/// 以前はセトリだけの画面だった。ライブの画面と 1 つにまとめたので、ここは呼び出し側の
/// 形 (`SetlistView(show:)`) を保つための薄い入口。
struct SetlistView: View {
    let show: Show
    /// DetailSheetView の NavigationStack 内に置かれた時に渡される push クロージャ。
    var navigate: ((DetailDestination) -> Void)? = nil
    /// 「次のライブ」の「セトリを予想」からは予想のタブで開く。
    var opensPrediction: Bool = false

    init(show: Show, navigate: ((DetailDestination) -> Void)? = nil, opensPrediction: Bool = false) {
        self.show = show
        self.navigate = navigate
        self.opensPrediction = opensPrediction
    }

    var body: some View {
        ShowPageView(show: show, navigate: navigate, opensPrediction: opensPrediction)
    }
}
