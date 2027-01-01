#if DEBUG || LIVE_CLOCK_PREVIEW
import SwiftUI

/// 設定の「開発者向け」(DEBUG と確認用のビルドだけ)。ライブのタブの日時を差し替え、公演の無い日でも本日開催を触れるようにする。
struct DeveloperSettingsSection: View {
    @AppStorage(LiveClock.storageKey) private var clockOverride = ""

    var body: some View {
        ImasListSection(
            "開発者向け",
            footer: "ライブのタブの「今」だけを差し替えます。その時刻にまだ終わっていない公演のセトリは、登録されていないものとして出します。記録や同期の日時は変わりません。"
        ) {
            ImasSelectableRow(title: "本当の日時", isSelected: clockOverride.isEmpty) { clockOverride = "" }
            ForEach(LiveClock.presets, id: \.self) { preset in
                ImasSelectableRow(title: preset, isSelected: clockOverride == preset) { clockOverride = preset }
            }
        }
    }
}
#endif
