/*
 * Captions — capture & name sheet. Shows the frozen frame just grabbed from the
 * glasses so you can see exactly what you're teaching, then name the mood.
 */

import SwiftUI
import UIKit

struct CaptureCaptionSheet: View {
  let frame: UIImage?
  /// Existing captions, offered as quick chips so multi-angle rules reuse the same name.
  let existingCaptions: [String]
  let onSave: (String) -> Void

  @Environment(\.dismiss) private var dismiss
  @State private var text = ""
  @FocusState private var focused: Bool

  var body: some View {
    NavigationStack {
      ZStack {
        CatBackground()

        ScrollView {
          VStack(spacing: 20) {
            if let frame {
              Image(uiImage: frame)
                .resizable()
                .scaledToFill()
                .frame(height: 240)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                  RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white, lineWidth: 4)
                )
                .shadow(color: Color.catInk.opacity(0.12), radius: 14, y: 8)
            }

            VStack(spacing: 6) {
              Text("What does this mean? 🐾")
                .font(.catSerif(22, .semibold))
                .foregroundStyle(Color.catInk)
              Text("Name the mood. Capture a few angles with the same name for better matching.")
                .font(.catSerif(13))
                .foregroundStyle(Color.catInkSoft)
                .multilineTextAlignment(.center)
            }

            TextField("e.g. wants snacks", text: $text)
              .font(.catSerif(18))
              .foregroundStyle(Color.catInk)
              .multilineTextAlignment(.center)
              .focused($focused)
              .submitLabel(.done)
              .onSubmit(save)
              .padding(.vertical, 16)
              .padding(.horizontal, 20)
              .background(.white, in: Capsule())
              .overlay(Capsule().stroke(Color.catPink.opacity(0.35), lineWidth: 1.5))

            if !existingCaptions.isEmpty {
              VStack(spacing: 8) {
                Text("or reuse")
                  .font(.catSerif(12))
                  .foregroundStyle(Color.catInkSoft)
                FlowChips(items: existingCaptions) { text = $0 }
              }
            }

            CatButton(title: "Save caption", systemImage: "heart.fill", isDisabled: text.trimmingCharacters(in: .whitespaces).isEmpty) {
              save()
            }
          }
          .padding(24)
        }
      }
      .navigationTitle("New caption")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
            .tint(Color.catInkSoft)
        }
      }
      .onAppear { focused = true }
    }
  }

  private func save() {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    onSave(trimmed)
    dismiss()
  }
}

/// Simple wrapping row of tappable caption chips.
private struct FlowChips: View {
  let items: [String]
  let onTap: (String) -> Void

  var body: some View {
    // De-duplicate while preserving order.
    let unique = Array(NSOrderedSet(array: items)) as? [String] ?? items
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
      ForEach(unique, id: \.self) { item in
        Button { onTap(item) } label: {
          Text(item)
            .font(.catSerif(13, .medium))
            .foregroundStyle(Color.catInk)
            .lineLimit(1)
            .padding(.vertical, 8)
            .padding(.horizontal, 14)
            .background(Color.catYellowSoft, in: Capsule())
        }
        .buttonStyle(.plain)
      }
    }
  }
}
