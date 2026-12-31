//
//  LaunchAtLoginModel.swift
//  Disks
//
//  Created by Kyle Erhabor on 12/30/26.
//

import AppKit
import Foundation
import Observation
import OSLog
import ServiceManagement

extension Logger {
  static let launchAtLogin = Self(subsystem: Bundle.appID, category: "LaunchAtLogin")
}

@Observable
@MainActor
final class LaunchAtLoginModel {
  private let queue = DispatchQueue(label: "\(Bundle.appID).launch-at-login", target: .global(qos: .default))
  private var serviceStatus: SMAppService.Status?
  private var requestedEnabled: Bool?
  @ObservationIgnored private var signalContinuation: AsyncStream<Void>.Continuation?
  @ObservationIgnored private var workerTask: Task<Void, Never>?
  @ObservationIgnored private var notificationTask: Task<Void, Never>?

  var confirmedEnabled: Bool? {
    switch self.serviceStatus {
      case .enabled, .requiresApproval:
        true
      case .notRegistered, .notFound:
        false
      case nil:
        nil
      @unknown default:
        nil
    }
  }

  var isToggleOn: Bool {
    get {
      self.requestedEnabled ?? self.confirmedEnabled ?? false
    }
    set {
      self.setEnabled(newValue)
    }
  }

  var isToggleDisabled: Bool {
    self.serviceStatus == nil
  }

  var requiresApproval: Bool {
    self.serviceStatus == .requiresApproval
  }

  func start() {
    guard self.workerTask == nil else {
      return
    }

    let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
    self.signalContinuation = continuation
    self.workerTask = Task { [weak self] in
      for await _ in stream {
        guard let self else {
          return
        }

        await self.handleSignal()
      }
    }

    self.notificationTask = Task { [weak self] in
      for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
        guard let self else {
          return
        }

        self.signal()
      }
    }

    self.signal()
  }

  func stop() {
    self.notificationTask?.cancel()
    self.notificationTask = nil

    self.workerTask?.cancel()
    self.workerTask = nil

    self.signalContinuation?.finish()
    self.signalContinuation = nil
  }

  func setEnabled(_ enabled: Bool) {
    self.requestedEnabled = enabled
    self.signal()
  }

  func openLoginItems() {
    SMAppService.openSystemSettingsLoginItems()
  }

  private func signal() {
    self.signalContinuation?.yield()
  }

  private func handleSignal() async {
    while let target = self.requestedEnabled {
      self.serviceStatus = await self.reconcile(target: target)

      if self.requestedEnabled == target {
        self.requestedEnabled = nil
      }
    }

    self.serviceStatus = await self.readStatus()
  }

  private func readStatus() async -> SMAppService.Status {
    await schedule(on: self.queue) {
      SMAppService.mainApp.status
    }
  }

  private func reconcile(target: Bool) async -> SMAppService.Status {
    await schedule(on: self.queue) {
      let service = SMAppService.mainApp

      switch (target, service.status) {
        case (true, .notRegistered), (true, .notFound):
          do {
            try service.register()
          } catch {
            if self.shouldLog(error) {
              Logger.launchAtLogin.error("Could not register login item: \(error)")
            }
          }
        case (false, .enabled), (false, .requiresApproval):
          do {
            try service.unregister()
          } catch {
            if self.shouldLog(error) {
              Logger.launchAtLogin.error("Could not unregister login item: \(error)")
            }
          }
        default:
          break
      }

      return service.status
    }
  }

  private nonisolated func shouldLog(_ error: any Error) -> Bool {
    let error = error as NSError

    return error.domain != SMAppServiceErrorDomain
      || (error.code != kSMErrorAlreadyRegistered && error.code != kSMErrorJobNotFound)
  }

}
