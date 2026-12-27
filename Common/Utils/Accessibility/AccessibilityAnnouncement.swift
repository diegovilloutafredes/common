//
//  AccessibilityAnnouncement.swift
//

import UIKit

// MARK: - AccessibilityAnnouncement
/// The announcements Common's transient messages make to assistive technologies.
enum AccessibilityAnnouncement {

    /// Posts a message as an accessibility announcement. Injectable seam: no assistive technology runs in a test
    /// process, so a post has nothing to observe there.
    @MainActor static var post: Handler<String> = { UIAccessibility.post(notification: .announcement, argument: $0) }
}
