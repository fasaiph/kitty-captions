/*
 * Captions — on-device caption matching engine.
 *
 * Compares each live video frame against a set of user-captured "reference"
 * frames using Apple's Vision image feature prints (on-device embeddings).
 * The closest reference under `matchThreshold` becomes the live caption.
 *
 * Distance scale note: VNFeaturePrintObservation distances are NOT normalized
 * to 0...1 — identical images are ~0 and the value grows with dissimilarity.
 * The UI shows the live distance so the threshold can be calibrated on a real cat.
 */

import Foundation
import Observation
import SwiftUI
import UIKit
import Vision

/// A single user-defined rule: "if a frame looks like this -> show this caption".
struct CaptionReference: Identifiable {
  let id: UUID
  var caption: String
  var thumbnail: UIImage
  var featurePrint: VNFeaturePrintObservation?

  init(id: UUID = UUID(), caption: String, thumbnail: UIImage, featurePrint: VNFeaturePrintObservation? = nil) {
    self.id = id
    self.caption = caption
    self.thumbnail = thumbnail
    self.featurePrint = featurePrint
  }
}

@MainActor
@Observable
final class CaptionEngine {
  // MARK: - State

  /// All saved reference rules.
  private(set) var references: [CaptionReference] = []

  /// Caption to show right now (best match that is within `matchThreshold`).
  var currentCaption: String?

  /// Best match regardless of threshold — shown faded for calibration.
  var bestCaption: String?

  /// Distance of the best match (lower = closer). Surfaced so the user can tune `matchThreshold`.
  var currentDistance: Float?

  /// Frames whose best match is at or below this distance produce a caption.
  /// Vision feature-print distances run ~0 (identical) to ~1 (very different scene).
  var matchThreshold: Float = 0.75

  /// How long a caption stays on screen after the last matching frame.
  var captionHoldDuration: TimeInterval = 5.0

  /// A caption must match this many consecutive frames before it appears
  /// (debounce to stop flickering).
  var requiredConsecutiveMatches: Int = 3

  /// Live count of consecutive frames matching the current candidate (debug).
  private(set) var consecutiveMatches: Int = 0

  /// Called whenever the visible caption changes (text to show, or nil to clear).
  /// Used to mirror the caption onto the glasses HUD.
  var onDisplayCaption: ((String?) -> Void)?

  // MARK: - Private

  private let visionQueue = DispatchQueue(label: "com.fasai.captions.vision", qos: .userInitiated)
  private var lastProcessed = Date.distantPast
  private let minInterval: TimeInterval = 0.35  // throttle to ~3 matches/sec
  private var isProcessing = false
  private var captionHideTask: Task<Void, Never>?
  /// The caption currently accumulating consecutive matches.
  private var candidateCaption: String?

  private let storeDirectory: URL

  // MARK: - Init

  init() {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    storeDirectory = docs.appendingPathComponent("CaptionRefs", isDirectory: true)
    try? FileManager.default.createDirectory(at: storeDirectory, withIntermediateDirectories: true)
    loadReferences()
  }

  // MARK: - Live matching

  /// Feed a live frame. Throttled and dropped while a previous match is in flight.
  func ingest(_ image: UIImage) {
    let now = Date()
    guard now.timeIntervalSince(lastProcessed) >= minInterval else { return }
    guard !references.isEmpty, !isProcessing, let cg = image.cgImage else { return }
    lastProcessed = now
    isProcessing = true

    let refs = references
    visionQueue.async {
      let match = Self.bestMatch(for: cg, in: refs)
      Task { @MainActor in
        self.isProcessing = false
        if let (caption, distance) = match, distance <= self.matchThreshold {
          self.bestCaption = caption
          self.currentDistance = distance
          // Count consecutive frames matching the same caption. Only once the
          // streak reaches the required count do we show it — this debounces
          // flicker. A different caption (or a miss) restarts the streak.
          if caption == self.candidateCaption {
            self.consecutiveMatches += 1
          } else {
            self.candidateCaption = caption
            self.consecutiveMatches = 1
          }
          if self.consecutiveMatches >= self.requiredConsecutiveMatches {
            // (Re)show and reset the hold timer. Non-matches don't clear the
            // visible caption — it lingers and fades via captionHoldDuration.
            self.showCaption(caption)
          }
        } else {
          // No match this frame: report closest for calibration, reset streak.
          self.bestCaption = match?.0
          self.currentDistance = match?.1
          self.candidateCaption = nil
          self.consecutiveMatches = 0
        }
      }
    }
  }

  /// Shows a caption and schedules it to clear after `captionHoldDuration`
  /// from the most recent match.
  private func showCaption(_ caption: String) {
    setCurrentCaption(caption)
    captionHideTask?.cancel()
    let hold = captionHoldDuration
    captionHideTask = Task { [weak self] in
      try? await Task.sleep(nanoseconds: UInt64(hold * 1_000_000_000))
      guard !Task.isCancelled else { return }
      self?.setCurrentCaption(nil)
    }
  }

  /// Single funnel for caption changes so the HUD callback fires consistently.
  private func setCurrentCaption(_ text: String?) {
    guard currentCaption != text else { return }
    currentCaption = text
    onDisplayCaption?(text)
  }

  // MARK: - Reference management

  /// Capture the given frame as a new reference rule with the given caption.
  func addReference(from image: UIImage, caption: String) {
    let trimmed = caption.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, let cg = image.cgImage else { return }
    let thumb = image.captionsThumbnail(maxDimension: 320)
    let id = UUID()

    visionQueue.async {
      let print = Self.featurePrint(for: cg)
      Task { @MainActor in
        var ref = CaptionReference(id: id, caption: trimmed, thumbnail: thumb)
        ref.featurePrint = print
        self.references.append(ref)
        self.persist(ref, image: thumb)
      }
    }
  }

  func removeReference(_ ref: CaptionReference) {
    references.removeAll { $0.id == ref.id }
    try? FileManager.default.removeItem(at: imageURL(for: ref.id))
    saveIndex()
  }

  /// Removes every reference photo sharing a caption.
  func removeCaption(_ caption: String) {
    for ref in references where ref.caption == caption {
      try? FileManager.default.removeItem(at: imageURL(for: ref.id))
    }
    references.removeAll { $0.caption == caption }
    saveIndex()
  }

  /// Renames every reference photo from `old` caption to `new`.
  func renameCaption(from old: String, to new: String) {
    let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, trimmed != old else { return }
    var changed = false
    for i in references.indices where references[i].caption == old {
      references[i].caption = trimmed
      changed = true
    }
    if changed { saveIndex() }
  }

  // MARK: - Vision

  nonisolated private static func featurePrint(for cgImage: CGImage) -> VNFeaturePrintObservation? {
    let request = VNGenerateImageFeaturePrintRequest()
    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    do {
      try handler.perform([request])
    } catch {
      return nil
    }
    return request.results?.first as? VNFeaturePrintObservation
  }

  nonisolated private static func bestMatch(
    for cgImage: CGImage,
    in refs: [CaptionReference]
  ) -> (String, Float)? {
    guard let livePrint = featurePrint(for: cgImage) else { return nil }
    var best: (String, Float)?
    for ref in refs {
      guard let refPrint = ref.featurePrint else { continue }
      var distance: Float = 0
      do {
        try livePrint.computeDistance(&distance, to: refPrint)
      } catch {
        continue
      }
      if best == nil || distance < best!.1 {
        best = (ref.caption, distance)
      }
    }
    return best
  }

  // MARK: - Persistence

  private func imageURL(for id: UUID) -> URL {
    storeDirectory.appendingPathComponent("\(id.uuidString).jpg")
  }

  private var indexURL: URL {
    storeDirectory.appendingPathComponent("index.json")
  }

  private struct StoredRule: Codable {
    let id: UUID
    let caption: String
  }

  private func persist(_ ref: CaptionReference, image: UIImage) {
    if let data = image.jpegData(compressionQuality: 0.8) {
      try? data.write(to: imageURL(for: ref.id))
    }
    saveIndex()
  }

  private func saveIndex() {
    let rules = references.map { StoredRule(id: $0.id, caption: $0.caption) }
    if let data = try? JSONEncoder().encode(rules) {
      try? data.write(to: indexURL)
    }
  }

  private func loadReferences() {
    guard let data = try? Data(contentsOf: indexURL),
          let rules = try? JSONDecoder().decode([StoredRule].self, from: data) else { return }

    // Load thumbnails synchronously so the UI shows them immediately…
    var loaded: [CaptionReference] = []
    for rule in rules {
      guard let img = UIImage(contentsOfFile: imageURL(for: rule.id).path) else { continue }
      loaded.append(CaptionReference(id: rule.id, caption: rule.caption, thumbnail: img))
    }
    references = loaded

    // …then recompute feature prints off the main thread.
    let snapshot = loaded
    visionQueue.async {
      var prints: [UUID: VNFeaturePrintObservation] = [:]
      for ref in snapshot {
        if let cg = ref.thumbnail.cgImage, let p = Self.featurePrint(for: cg) {
          prints[ref.id] = p
        }
      }
      Task { @MainActor in
        for i in self.references.indices {
          self.references[i].featurePrint = prints[self.references[i].id]
        }
      }
    }
  }
}

// MARK: - Helpers

private extension UIImage {
  /// Aspect-fit downscale used for stored reference thumbnails.
  func captionsThumbnail(maxDimension: CGFloat) -> UIImage {
    let maxSide = max(size.width, size.height)
    guard maxSide > maxDimension else { return self }
    let scale = maxDimension / maxSide
    let newSize = CGSize(width: size.width * scale, height: size.height * scale)
    let format = UIGraphicsImageRendererFormat.default()
    format.scale = 1
    return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
      draw(in: CGRect(origin: .zero, size: newSize))
    }
  }
}
