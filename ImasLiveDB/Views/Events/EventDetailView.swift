import SwiftUI

/// ライブから開く入口。中身は公演の画面 (`ShowPageView`) で、どの日を出すかは画面が決める
/// (今日以降の最初の公演。全部終わっていれば最初の公演)。
///
/// 以前は公演の一覧・出演・情報の画面で、日を選んでからセトリの画面へ進んでいた。
/// 1 つにまとめたので、ここは呼び出し側の形 (`EventDetailView(event:)`) を保つための薄い入口。
struct EventDetailView: View {
    let event: Event
    /// DetailSheetView の NavigationStack 内に置かれた時に渡される push クロージャ。
    var navigate: ((DetailDestination) -> Void)? = nil

    var body: some View {
        ShowPageView(event: event, navigate: navigate)
    }
}
