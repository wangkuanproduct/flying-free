import Testing
@testable import ZhidianClient

/// The gate is open by default (flyingfree-client and tests read the grant as before); only
/// the app closes it on a fresh install until it has asked (AccessibilityCheck).
@Test func theAccessibilityGateIsOpenUnlessTheAppClosesIt() {
    #expect(AXPermission.mayCheck())
}
