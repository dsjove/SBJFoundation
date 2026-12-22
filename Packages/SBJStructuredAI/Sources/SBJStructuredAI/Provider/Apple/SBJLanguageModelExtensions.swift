#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels

/// Native measurements only. Unsupported measurements remain unknown.
/// Distinct names avoid shadowing native tokenCount overloads.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension LanguageModel {
 func measuredTokens(for text: String) async throws -> Int? {
  guard let system = self as? SystemLanguageModel else { return nil }
  return try await system.tokenCount(for: text)
 }
 func measuredTokens(for instructions: Instructions) async throws -> Int? {
  guard let system = self as? SystemLanguageModel else { return nil }
  return try await system.tokenCount(for: instructions)
 }
 func measuredTokens(for tools: [any Tool]) async throws -> Int? {
  guard let system = self as? SystemLanguageModel else { return nil }
  return try await system.tokenCount(for: tools)
 }
 func measuredContextCapacity() async throws -> Int? {
  if let system = self as? SystemLanguageModel { return system.contextSize }
  if let cloud = self as? PrivateCloudComputeLanguageModel { return try await cloud.contextSize }
  return nil
 }
}
#endif
