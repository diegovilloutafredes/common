//
//  AnnouncementRecorder.swift
//

/// Collects what a test's replacement of `AccessibilityAnnouncement.post` receives.
final class AnnouncementRecorder {
    var messages: [String] = []
}
