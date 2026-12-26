import SwiftUI

/// El aviso va en una franja debajo del notch (la cámara tapa el centro de arriba).
struct NotchNoticeView: View {
    let notice: NotchModel.Notice
    let notchHeight: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: notchHeight)
            HStack(spacing: 7) {
                Image(systemName: notice.kind.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(notice.kind.tint)
                Text(notice.text)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(2)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)
        }
    }
}
