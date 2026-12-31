//
//  DisksApp.swift
//  Disks
//
//  Created by Kyle Erhabor on 7/16/26.
//

import SwiftUI

@main
struct DisksApp: App {
  @NSApplicationDelegateAdaptor private var delegate: AppDelegate

  var body: some Scene {
    AppScene()
      .environment(self.delegate.disks)
      .environment(self.delegate.launchAtLogin)
  }
}
