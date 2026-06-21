/*
 * Captions — onboarding / connect screen (shown before the glasses are registered).
 */

import MWDATCore
import SwiftUI

struct HomeScreenView: View {
  var viewModel: WearablesViewModel

  var body: some View {
    ZStack {
      CatBackground()

      VStack(spacing: 0) {
        Spacer()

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
          Text("know what your kitty\nis feeling, in real time ⋆˚🐾")
            .font(.catSerif(17))
            .foregroundStyle(Color.catInkSoft)
            .multilineTextAlignment(.center)
        }

        Spacer()

        VStack(spacing: 16) {
           forEachTip

          Text("You'll pop over to the Meta AI app to confirm the connection.")
            .font(.catSerif(13))
            .foregroundStyle(Color.catInkSoft)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

          CatButton(
            title: viewModel.registrationState == .registering ? "Connecting…" : "Connect my glasses",
            systemImage: "pawprint.fill",
            kind: .primary,
            isDisabled: viewModel.registrationState == .registering
          ) {
            viewModel.connectGlasses()
          }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 28)
      }
    }
  }

  private var forEachTip: some View {
    VStack(spacing: 12) {
      tip(icon: "eye.fill", title: "Glasses-eye view", text: "Your kitty, seen from your point of view.")
      tip(icon: "sparkles", title: "Mood captions", text: "Real-time captions of what your cat wants.")
      tip(icon: "eyeglasses", title: "On the lens", text: "Moods appear right on your glasses display.")
    }
    .padding(18)
    .catCard()
  }

  private func tip(icon: String, title: String, text: String) -> some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: icon)
        .foregroundStyle(Color.catPink)
        .frame(width: 26)
        .padding(.top, 2)
      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.catSerif(16, .semibold))
          .foregroundStyle(Color.catInk)
        Text(text)
          .font(.catSerif(13))
          .foregroundStyle(Color.catInkSoft)
      }
      Spacer(minLength: 0)
    }
  }
}
