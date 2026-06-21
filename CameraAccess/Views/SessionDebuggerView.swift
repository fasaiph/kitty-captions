/*
 * Captions — Session Debugger. The "peek under the hood" screen: the live
 * glasses feed (small), the current caption, the closest-match distance, the
 * sensitivity slider, and the HUD pipeline status. Hidden in Settings.
 */

import SwiftUI

struct SessionDebuggerView: View {
  @Bindable var viewModel: StreamSessionViewModel
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    ZStack {
      CatBackground()

      ScrollView {
        VStack(spacing: 18) {
          // Live feed (small)
          VStack(alignment: .leading, spacing: 10) {
            label("What your glasses see", icon: "video.fill")
            ZStack {
              RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.catInk.opacity(0.06))
              if let frame = viewModel.currentVideoFrame, viewModel.hasReceivedFirstFrame {
                Image(uiImage: frame)
                  .resizable()
                  .scaledToFill()
              } else {
                VStack(spacing: 8) {
                  Image(systemName: "zzz")
                    .font(.system(size: 28))
                    .foregroundStyle(Color.catInkSoft)
                  Text("No live feed — start a session first")
                    .font(.catSerif(13))
                    .foregroundStyle(Color.catInkSoft)
                }
              }
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
          }
          .padding(18)
          .catCard()

          // Current caption
          VStack(alignment: .leading, spacing: 10) {
            label("Current caption", icon: "text.bubble.fill")
            Text(viewModel.captionEngine.currentCaption ?? "—")
              .font(.catSerif(22, .semibold))
              .foregroundStyle(viewModel.captionEngine.currentCaption == nil ? Color.catInkSoft : Color.catInk)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(18)
          .catCard()

          // Calibration
          VStack(alignment: .leading, spacing: 12) {
            label("Calibration", icon: "scope")
            ThresholdControl(engine: viewModel.captionEngine, showLiveDistance: true)
          }
          .padding(18)
          .catCard()

          // HUD pipeline status
          VStack(alignment: .leading, spacing: 8) {
            label("HUD status", icon: "eyeglasses")
            Text(viewModel.displayPresenter.statusText)
              .font(.catSerif(13).monospacedDigit())
              .foregroundStyle(Color.catInkSoft)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(18)
          .catCard()
        }
        .padding(20)
      }
    }
    .navigationTitle("Session Debugger")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button("Done") { dismiss() }
          .font(.catSerif(16, .semibold))
          .tint(Color.catPinkDeep)
      }
    }
  }

  private func label(_ text: String, icon: String) -> some View {
    HStack(spacing: 8) {
      Image(systemName: icon).foregroundStyle(Color.catPink)
      Text(text).font(.catSerif(16, .semibold)).foregroundStyle(Color.catInk)
    }
  }
}
