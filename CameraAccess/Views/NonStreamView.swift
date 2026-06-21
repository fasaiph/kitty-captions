/*
 * Captions — Home (registered, not yet streaming).
 *
 * The everyday surface: just Start Session + My Cat's Captions, plus a discreet
 * gear for Settings. Connection / update prompts appear here when needed.
 */

import MWDATCore
import SwiftUI

struct NonStreamView: View {
  var viewModel: StreamSessionViewModel
  @Bindable var wearablesVM: WearablesViewModel

  @State private var showSettings = false
  @State private var showReferences = false
  @State private var sheetHeight: CGFloat = 300

  private var isUpdateRequired: Bool {
    wearablesVM.requiresFirmwareUpdate || viewModel.requiresDATAppUpdate
  }

  var body: some View {
    ZStack {
      CatBackground()

      VStack(spacing: 0) {
        // Top bar
        HStack {
          Spacer()
          Button { showSettings = true } label: {
            Image(systemName: "gearshape.fill")
              .font(.system(size: 20))
              .foregroundStyle(Color.catInkSoft)
              .padding(10)
              .background(.white, in: Circle())
              .shadow(color: Color.catInk.opacity(0.1), radius: 6, y: 3)
          }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)

        Spacer()

        // Hero
        VStack(spacing: 18) {
          ZStack {
            Circle().fill(Color.catPinkSoft).frame(width: 150, height: 150)
            Image(systemName: "cat.fill")
              .font(.system(size: 70))
              .foregroundStyle(Color.catPink)
          }
          Text("Captions")
            .font(.catSerif(48, .bold))
            .foregroundStyle(Color.catInk)
          Text("real-time kitty moods,\nright on your glasses ⋆˚🐾")
            .font(.catSerif(17))
            .foregroundStyle(Color.catInkSoft)
            .multilineTextAlignment(.center)
        }

        Spacer()

        // Status + actions
        VStack(spacing: 14) {
          connectionBadge

          if isUpdateRequired {
            updateSection
          }

          CatButton(
            title: "Start Session",
            systemImage: "sparkles",
            kind: .primary,
            isDisabled: !viewModel.hasActiveDevice || isUpdateRequired
          ) {
            Task { await viewModel.handleStartStreaming() }
          }

          CatButton(
            title: "My Cat's Captions",
            systemImage: "heart.text.square.fill",
            kind: .secondary
          ) {
            showReferences = true
          }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
      }
    }
    .sheet(isPresented: $showReferences) {
      NavigationStack { ReferencesView(engine: viewModel.captionEngine) }
    }
    .sheet(isPresented: $showSettings) {
      SettingsView(viewModel: viewModel, wearablesVM: wearablesVM)
    }
    .sheet(isPresented: $wearablesVM.showGettingStartedSheet) {
      GettingStartedSheetView(height: $sheetHeight)
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
    }
  }

  private var connectionBadge: some View {
    HStack(spacing: 8) {
      Circle()
        .fill(viewModel.hasActiveDevice ? Color.green.opacity(0.6) : Color.catYellow)
        .frame(width: 9, height: 9)
      Text(viewModel.hasActiveDevice ? "Glasses connected" : "Looking for your glasses…")
        .font(.catSerif(14))
        .foregroundStyle(Color.catInkSoft)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .background(.white.opacity(0.7), in: Capsule())
  }

  private var updateSection: some View {
    VStack(spacing: 10) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: "exclamationmark.circle.fill")
          .foregroundStyle(Color.catPinkDeep)
        Text(updateMessage)
          .font(.catSerif(13))
          .foregroundStyle(Color.catInk)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
      }
      .padding(14)
      .background(Color.catYellowSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

      if wearablesVM.requiresFirmwareUpdate {
        CatButton(title: "Update firmware", systemImage: "arrow.down.circle", kind: .secondary) {
          Task { await wearablesVM.openFirmwareUpdate() }
        }
      }
      if viewModel.requiresDATAppUpdate {
        CatButton(title: "Update app on glasses", systemImage: "arrow.down.circle", kind: .secondary) {
          Task { await wearablesVM.openDATGlassesAppUpdate() }
        }
      }
    }
  }

  private var updateMessage: String {
    if wearablesVM.requiresFirmwareUpdate && viewModel.requiresDATAppUpdate {
      return "Your glasses need a firmware and app update before we can start."
    }
    if wearablesVM.requiresFirmwareUpdate {
      return "Your glasses need a firmware update before we can start."
    }
    return "The app on your glasses needs an update before we can start."
  }
}

// MARK: - Getting started sheet (shown once after connecting)

struct GettingStartedSheetView: View {
  @Environment(\.dismiss) var dismiss
  @Binding var height: CGFloat

  var body: some View {
    ZStack {
      CatBackground()
      VStack(spacing: 22) {
        Text("Welcome! 🐱")
          .font(.catSerif(24, .bold))
          .foregroundStyle(Color.catInk)

        VStack(spacing: 14) {
          tip(icon: "eye.fill", text: "Start a session — your glasses camera watches your kitty.")
          tip(icon: "plus.circle.fill", text: "Tap ＋ to teach a mood: snap your cat and name it.")
          tip(icon: "sparkles", text: "When your cat looks that way again, the caption pops up on your glasses.")
        }

        CatButton(title: "Let's go", systemImage: "pawprint.fill") { dismiss() }
      }
      .padding(24)
      .background(
        GeometryReader { geo -> Color in
          DispatchQueue.main.async { height = geo.size.height }
          return Color.clear
        }
      )
    }
  }

  private func tip(icon: String, text: String) -> some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: icon)
        .foregroundStyle(Color.catPink)
        .frame(width: 24)
      Text(text)
        .font(.catSerif(15))
        .foregroundStyle(Color.catInk)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
  }
}
