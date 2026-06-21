/*
 * Captions — active session screen.
 *
 * The caption is the hero: your kitty's current mood shown big in serif on a
 * pastel card, mirrored live on the glasses HUD. A small "what your glasses see"
 * preview helps you aim when capturing new captions. The raw video + calibration
 * live in the Session Debugger (Settings), not here.
 */

import MWDATCore
import SwiftUI

struct StreamView: View {
  @Bindable var viewModel: StreamSessionViewModel
  var wearablesVM: WearablesViewModel

  @State private var showAddCaption = false
  @State private var showReferences = false
  @State private var showSettings = false
  /// The frame frozen at the moment ＋ was tapped — this exact image is saved.
  @State private var capturedFrame: UIImage?

  private var engine: CaptionEngine { viewModel.captionEngine }

  var body: some View {
    ZStack {
      CatBackground()

      VStack(spacing: 0) {
        topBar
        Spacer(minLength: 8)
        captionHero
        Spacer(minLength: 8)
        miniPreview
        controls
      }
      .padding(.horizontal, 24)
      .padding(.bottom, 20)
    }
    .sheet(isPresented: $showAddCaption) {
      CaptureCaptionSheet(
        frame: capturedFrame,
        existingCaptions: engine.references.map(\.caption),
        // Save the FROZEN frame captured at tap time (not the live frame),
        // appending a new reference — existing captions are never touched.
        onSave: { caption in
          if let frame = capturedFrame {
            engine.addReference(from: frame, caption: caption)
          }
        }
      )
    }
    .sheet(isPresented: $showReferences) {
      NavigationStack { ReferencesView(engine: engine) }
    }
    .sheet(isPresented: $showSettings) {
      SettingsView(viewModel: viewModel, wearablesVM: wearablesVM)
    }
    .onDisappear {
      Task {
        if viewModel.streamingStatus != .stopped {
          await viewModel.stopSession()
        }
      }
    }
  }

  // MARK: - Top bar

  private var topBar: some View {
    HStack {
      HStack(spacing: 8) {
        PulsingDot()
        Text("Session active")
          .font(.catSerif(15, .medium))
          .foregroundStyle(Color.catInkSoft)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 8)
      .background(.white.opacity(0.7), in: Capsule())

      Spacer()

      Button { showSettings = true } label: {
        Image(systemName: "gearshape.fill")
          .font(.system(size: 19))
          .foregroundStyle(Color.catInkSoft)
          .padding(10)
          .background(.white, in: Circle())
          .shadow(color: Color.catInk.opacity(0.1), radius: 6, y: 3)
      }
    }
    .padding(.top, 8)
  }

  // MARK: - Caption hero

  private var captionHero: some View {
    VStack(spacing: 18) {
      ZStack {
        Circle().fill(Color.catPinkSoft).frame(width: 96, height: 96)
        Image(systemName: "cat.fill")
          .font(.system(size: 44))
          .foregroundStyle(Color.catPink)
      }

      if let caption = engine.currentCaption {
        Text(caption)
          .font(.catSerif(34, .bold))
          .foregroundStyle(Color.catInk)
          .multilineTextAlignment(.center)
          .transition(.scale(scale: 0.9).combined(with: .opacity))
          .id(caption)
      } else {
        VStack(spacing: 6) {
          Text("Watching your kitty…")
            .font(.catSerif(26, .semibold))
            .foregroundStyle(Color.catInk)
          Text("moods will appear here & on your glasses ⋆˚🐾")
            .font(.catSerif(14))
            .foregroundStyle(Color.catInkSoft)
            .multilineTextAlignment(.center)
        }
      }
    }
    .animation(.spring(duration: 0.3), value: engine.currentCaption)
    .frame(maxWidth: .infinity)
    .padding(.vertical, 32)
    .padding(.horizontal, 20)
    .catCard()
  }

  // MARK: - Mini preview

  private var miniPreview: some View {
    HStack(spacing: 12) {
      ZStack {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(Color.catInk.opacity(0.06))
        if let frame = viewModel.currentVideoFrame, viewModel.hasReceivedFirstFrame {
          Image(uiImage: frame)
            .resizable()
            .scaledToFill()
        } else {
          ProgressView().tint(Color.catPink)
        }
      }
      .frame(width: 76, height: 76)
      .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

      VStack(alignment: .leading, spacing: 3) {
        Text("What your glasses see")
          .font(.catSerif(14, .semibold))
          .foregroundStyle(Color.catInk)
        Text("Aim at your kitty, then tap ＋ to teach a new mood.")
          .font(.catSerif(12))
          .foregroundStyle(Color.catInkSoft)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
    .padding(12)
    .catCard()
    .padding(.bottom, 16)
  }

  // MARK: - Controls

  private var controls: some View {
    HStack(spacing: 12) {
      roundControl(icon: "plus", tint: Color.catPink, label: "Teach") {
        capturedFrame = viewModel.currentVideoFrame
        showAddCaption = true
      }
      roundControl(icon: "heart.text.square.fill", tint: Color.catBlue, label: "Captions") {
        showReferences = true
      }
      Spacer()
      Button {
        Task { await viewModel.stopSession() }
      } label: {
        Text("End")
          .font(.catSerif(17, .semibold))
          .foregroundStyle(Color.catPinkDeep)
          .padding(.horizontal, 28)
          .frame(height: 56)
          .background(.white, in: Capsule())
          .overlay(Capsule().stroke(Color.catPink.opacity(0.4), lineWidth: 1.5))
      }
      .buttonStyle(.plain)
    }
  }

  private func roundControl(icon: String, tint: Color, label: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 4) {
        Image(systemName: icon)
          .font(.system(size: 20, weight: .semibold))
          .foregroundStyle(.white)
          .frame(width: 56, height: 56)
          .background(tint, in: Circle())
          .shadow(color: tint.opacity(0.35), radius: 8, y: 4)
        Text(label)
          .font(.catSerif(11))
          .foregroundStyle(Color.catInkSoft)
      }
    }
    .buttonStyle(.plain)
  }
}

/// Soft pulsing "live" indicator.
private struct PulsingDot: View {
  @State private var on = false
  var body: some View {
    Circle()
      .fill(Color.catPink)
      .frame(width: 9, height: 9)
      .opacity(on ? 0.35 : 1)
      .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: on)
      .onAppear { on = true }
  }
}
