/*
 * Captions — Settings. Tucks away the "power user" bits: match sensitivity,
 * caption linger time, the reference manager, the session debugger, and the
 * glasses disconnect. Reachable from the discreet gear on Home / active session.
 */

import MWDATCore
import SwiftUI

struct SettingsView: View {
  @Bindable var viewModel: StreamSessionViewModel
  @Bindable var wearablesVM: WearablesViewModel
  @Environment(\.dismiss) private var dismiss

  @State private var showReferences = false
  @State private var showDebugger = false

  var body: some View {
    NavigationStack {
      ZStack {
        CatBackground()

        ScrollView {
          VStack(spacing: 18) {
            card(title: "Matching", icon: "scope") {
              ThresholdControl(engine: viewModel.captionEngine)

              Divider().padding(.vertical, 2)

              VStack(alignment: .leading, spacing: 10) {
                HStack {
                  Text("Caption linger")
                    .font(.catSerif(15, .semibold))
                    .foregroundStyle(Color.catInk)
                  Spacer()
                  Text("\(Int(viewModel.captionEngine.captionHoldDuration))s")
                    .font(.catSerif(15, .semibold).monospacedDigit())
                    .foregroundStyle(Color.catPinkDeep)
                }
                Slider(
                  value: Binding(
                    get: { viewModel.captionEngine.captionHoldDuration },
                    set: { viewModel.captionEngine.captionHoldDuration = $0 }
                  ),
                  in: 1...15,
                  step: 1
                )
                .tint(Color.catPink)
                Text("How long a caption stays after your kitty moves on.")
                  .font(.catSerif(11))
                  .foregroundStyle(Color.catInkSoft.opacity(0.85))
              }
            }

            card(title: "Captions", icon: "heart.text.square.fill") {
              navRow("My Cat's Captions", systemImage: "photo.on.rectangle.angled") {
                showReferences = true
              }
            }

            card(title: "Advanced", icon: "wrench.and.screwdriver.fill") {
              navRow("Session Debugger", systemImage: "waveform.path.ecg") {
                showDebugger = true
              }
            }

            card(title: "Glasses", icon: "eyeglasses") {
              Button {
                wearablesVM.disconnectGlasses()
                dismiss()
              } label: {
                HStack {
                  Image(systemName: "minus.circle.fill")
                  Text("Disconnect glasses")
                  Spacer()
                }
                .font(.catSerif(15, .medium))
                .foregroundStyle(Color.catPinkDeep)
              }
              .buttonStyle(.plain)
              .disabled(wearablesVM.registrationState != .registered)
            }
          }
          .padding(20)
        }
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
            .font(.catSerif(16, .semibold))
            .tint(Color.catPinkDeep)
        }
      }
      .sheet(isPresented: $showReferences) {
        NavigationStack { ReferencesView(engine: viewModel.captionEngine) }
      }
      .sheet(isPresented: $showDebugger) {
        NavigationStack { SessionDebuggerView(viewModel: viewModel) }
      }
    }
  }

  // MARK: - Building blocks

  private func card<Content: View>(
    title: String,
    icon: String,
    @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 8) {
        Image(systemName: icon)
          .foregroundStyle(Color.catPink)
        Text(title)
          .font(.catSerif(18, .semibold))
          .foregroundStyle(Color.catInk)
      }
      content()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(20)
    .catCard()
  }

  private func navRow(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack {
        Image(systemName: systemImage)
          .foregroundStyle(Color.catInkSoft)
        Text(title)
          .font(.catSerif(15, .medium))
          .foregroundStyle(Color.catInk)
        Spacer()
        Image(systemName: "chevron.right")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(Color.catInkSoft.opacity(0.6))
      }
    }
    .buttonStyle(.plain)
  }
}
