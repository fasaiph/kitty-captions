/*
 * Captions — manage saved caption rules ("My Cat's Captions").
 *
 * Each rule is a caption + one or more reference photos. Capturing several
 * angles with the same caption makes matching more reliable. Presented inside
 * an enclosing NavigationStack.
 */

import SwiftUI

struct ReferencesView: View {
  @Bindable var engine: CaptionEngine
  @Environment(\.dismiss) private var dismiss

  @State private var renamingCaption: String?
  @State private var renameText = ""

  private var groups: [(caption: String, refs: [CaptionReference])] {
    Dictionary(grouping: engine.references, by: \.caption)
      .map { (caption: $0.key, refs: $0.value) }
      .sorted { $0.caption.localizedCaseInsensitiveCompare($1.caption) == .orderedAscending }
  }

  var body: some View {
    ZStack {
      CatBackground()

      if engine.references.isEmpty {
        emptyState
      } else {
        ScrollView {
          VStack(spacing: 16) {
            ForEach(groups, id: \.caption) { group in
              groupCard(group)
            }
          }
          .padding(20)
        }
      }
    }
    .navigationTitle("My Cat's Captions")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button("Done") { dismiss() }
          .font(.catSerif(16, .semibold))
          .tint(Color.catPinkDeep)
      }
    }
    .alert("Rename caption", isPresented: renamingBinding) {
      TextField("Caption", text: $renameText)
      Button("Save") {
        if let old = renamingCaption { engine.renameCaption(from: old, to: renameText) }
        renamingCaption = nil
      }
      Button("Cancel", role: .cancel) { renamingCaption = nil }
    }
  }

  // MARK: - Group card

  private func groupCard(_ group: (caption: String, refs: [CaptionReference])) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(group.caption)
          .font(.catSerif(20, .semibold))
          .foregroundStyle(Color.catInk)
        Spacer()
        Button {
          renameText = group.caption
          renamingCaption = group.caption
        } label: {
          Image(systemName: "pencil").foregroundStyle(Color.catBlue)
        }
        .buttonStyle(.plain)
        Button {
          engine.removeCaption(group.caption)
        } label: {
          Image(systemName: "trash").foregroundStyle(Color.catPinkDeep)
        }
        .buttonStyle(.plain)
      }

      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 10) {
          ForEach(group.refs) { ref in
            thumbnail(ref)
          }
        }
      }

      Text("\(group.refs.count) photo\(group.refs.count == 1 ? "" : "s")")
        .font(.catSerif(12))
        .foregroundStyle(Color.catInkSoft)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(18)
    .catCard()
  }

  private func thumbnail(_ ref: CaptionReference) -> some View {
    Image(uiImage: ref.thumbnail)
      .resizable()
      .scaledToFill()
      .frame(width: 72, height: 72)
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(.white, lineWidth: 2))
      .overlay(alignment: .topTrailing) {
        Button {
          engine.removeReference(ref)
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 18))
            .foregroundStyle(.white, Color.catPinkDeep)
        }
        .buttonStyle(.plain)
        .offset(x: 6, y: -6)
      }
  }

  // MARK: - Empty state

  private var emptyState: some View {
    VStack(spacing: 16) {
      ZStack {
        Circle().fill(Color.catPinkSoft).frame(width: 120, height: 120)
        Image(systemName: "cat")
          .font(.system(size: 52))
          .foregroundStyle(Color.catPink)
      }
      Text("No captions yet")
        .font(.catSerif(24, .bold))
        .foregroundStyle(Color.catInk)
      Text("Start a session, aim at your kitty, tap ＋, and name what it means. Capture a few angles per caption for the best matching. 🐾")
        .font(.catSerif(15))
        .foregroundStyle(Color.catInkSoft)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
    }
  }

  private var renamingBinding: Binding<Bool> {
    Binding(
      get: { renamingCaption != nil },
      set: { if !$0 { renamingCaption = nil } }
    )
  }
}
