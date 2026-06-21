/*
 * Captions — renders the matched caption on the glasses in-lens display (HUD).
 *
 * The HUD runs on its OWN DeviceSession (selected via supportsDisplay), mirroring
 * Meta's DisplayAccess sample. A device is 1:1 with a session, so the camera
 * session must be fully stopped before this display session can start — camera
 * streaming and HUD output cannot run at the same time.
 *
 * Pushes are throttled to at most once per `minSendInterval` and only when the
 * caption text changes. `statusText` surfaces the pipeline state for debugging.
 */

import Foundation
import MWDATCore
import MWDATDisplay
import Observation

/// Builds the HUD view shown on the glasses.
enum CaptionDisplay {
  static func view(for text: String?) -> FlexBox {
    FlexBox(direction: .column, spacing: 0, alignment: .center, crossAlignment: .center) {
      if let text, !text.isEmpty {
        Text(text, style: .heading)
      }
    }
    .padding(24)
  }
}

@MainActor
@Observable
final class CaptionDisplayPresenter {
  /// Human-readable HUD pipeline state, shown on the phone for debugging.
  private(set) var statusText: String = "HUD: idle"

  @ObservationIgnored private let wearables: WearablesInterface
  @ObservationIgnored private var deviceSelector: AutoDeviceSelector
  @ObservationIgnored private var session: DeviceSession?
  /// True when we created `session` ourselves (and must stop it on detach).
  /// False when the HUD is sharing the camera's session.
  @ObservationIgnored private var ownsSession = false
  @ObservationIgnored private var display: Display?
  @ObservationIgnored private var stateToken: AnyListenerToken?
  @ObservationIgnored private var sessionStateTask: Task<Void, Never>?
  @ObservationIgnored private var sessionErrorTask: Task<Void, Never>?
  @ObservationIgnored private var displayStateTask: Task<Void, Never>?
  @ObservationIgnored private var displayStateContinuation: AsyncStream<DisplayState>.Continuation?
  @ObservationIgnored private var isReady = false

  // Change-detection (send to HUD immediately on any caption change)
  @ObservationIgnored private var desiredText: String?
  @ObservationIgnored private var hasDesired = false
  @ObservationIgnored private var lastSentText: String?
  @ObservationIgnored private var hasSent = false
  @ObservationIgnored private var flushTask: Task<Void, Never>?

  init(wearables: WearablesInterface) {
    self.wearables = wearables
    self.deviceSelector = AutoDeviceSelector(wearables: wearables, filter: { $0.supportsDisplay() })
  }

  // MARK: - Session + display lifecycle

  /// Brings up a dedicated display session and starts the HUD. The camera session
  /// MUST already be stopped (one session per device).
  /// Attach the HUD to an already-started session (e.g. the camera's), so the
  /// device hosts ONE session with both stream + display capabilities.
  func attach(to externalSession: DeviceSession) async {
    guard display == nil else { return }
    ownsSession = false
    session = externalSession
    statusText = "HUD: attaching to camera session…"
    await setupDisplay(on: externalSession)
  }

  func attach() async {
    guard session == nil else { return }
    ownsSession = true
    let displayCount = wearables.devices.filter {
      wearables.deviceForIdentifier($0)?.supportsDisplay() == true
    }.count
    statusText = "HUD: \(displayCount) display device(s); creating session…"
    do {
      let devSession = try wearables.createSession(deviceSelector: deviceSelector)
      session = devSession

      let stateStream = devSession.stateStream()
      let errorStream = devSession.errorStream()
      sessionStateTask = Task { [weak self] in
        for await state in stateStream {
          guard let self, !Task.isCancelled else { return }
          self.statusText = "HUD: session \(state)"
          switch state {
          case .started:
            await self.setupDisplay(on: devSession)
          case .stopped:
            self.isReady = false
            self.display = nil
          default:
            break
          }
        }
      }
      // Surface session errors — these can block the display from starting and
      // were previously invisible (the working sample listens to this stream).
      sessionErrorTask = Task { [weak self] in
        for await error in errorStream {
          guard let self, !Task.isCancelled else { return }
          self.statusText = "HUD: session error: \(error.localizedDescription)"
        }
      }

      try devSession.start()
    } catch {
      statusText = "HUD: session error: \(Self.describe(error))"
    }
  }

  private func setupDisplay(on devSession: DeviceSession) async {
    guard display == nil else { return }
    do {
      let capability = try devSession.addDisplay()

      let (stream, continuation) = AsyncStream.makeStream(of: DisplayState.self)
      displayStateContinuation = continuation
      stateToken = capability.statePublisher.listen { state in
        continuation.yield(state)
      }

      displayStateTask = Task { [weak self] in
        for await state in stream {
          guard let self, !Task.isCancelled else { return }
          self.statusText = "HUD: display \(state)"
          switch state {
          case .starting:
            break
          case .started:
            self.isReady = true
            await self.flush(force: true)
          case .stopping:
            self.isReady = false
          case .stopped:
            self.isReady = false
            self.stateToken = nil
            self.displayStateContinuation?.finish()
            self.displayStateContinuation = nil
            self.display = nil
          }
        }
      }

      display = capability
      statusText = "HUD: display added, starting…"
      await capability.start()
    } catch {
      statusText = "HUD: addDisplay error: \(Self.describe(error))"
    }
  }

  func detach() async {
    flushTask?.cancel()
    flushTask = nil
    stateToken = nil
    displayStateContinuation?.finish()
    displayStateContinuation = nil
    displayStateTask?.cancel()
    displayStateTask = nil
    sessionStateTask?.cancel()
    sessionStateTask = nil
    sessionErrorTask?.cancel()
    sessionErrorTask = nil
    await display?.stop()
    display = nil
    if ownsSession {
      session?.stop()
    }
    session = nil
    ownsSession = false
    isReady = false
    hasSent = false
    statusText = "HUD: detached"
  }

  var isAttached: Bool { session != nil }

  // MARK: - Caption updates (throttled, change-gated)

  /// Send a caption to the HUD immediately whenever it changes — appears,
  /// changes, or disappears. No time-based throttling.
  func show(_ text: String?) {
    desiredText = text
    hasDesired = true
    flushTask?.cancel()
    flushTask = Task { [weak self] in
      await self?.flush(force: false)
    }
  }

  private func flush(force: Bool) async {
    guard hasDesired else { return }
    let text = desiredText
    if !force, hasSent, text == lastSentText { return }  // no change → skip

    guard let display, isReady else {
      // Don't clobber the session/display state diagnostics — just wait; the
      // display's .started handler will force a flush once it's ready.
      return
    }

    do {
      try await display.send(CaptionDisplay.view(for: text))
      lastSentText = text
      hasSent = true
      statusText = "HUD: sent \"\(text ?? "(clear)")\""
    } catch {
      statusText = "HUD: send error: \(Self.describe(error))"
    }
  }

  private static func describe(_ error: Error) -> String {
    (error as? DisplayError)?.description ?? error.localizedDescription
  }
}
