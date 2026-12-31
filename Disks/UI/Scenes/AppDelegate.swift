//
//  AppDelegate.swift
//  Disks
//
//  Created by Kyle Erhabor on 7/16/26.
//

import AppKit

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
  let disks = DisksModel()
  let launchAtLogin = LaunchAtLoginModel()

  func applicationDidFinishLaunching(_ notification: Notification) {
    self.disks.start()
    self.launchAtLogin.start()
  }

  func applicationWillTerminate(_ notification: Notification) {
    self.launchAtLogin.stop()
    self.disks.stop()
  }
}
