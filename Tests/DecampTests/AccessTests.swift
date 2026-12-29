import AppKit
import ApplicationServices
import Testing
@testable import DecampKit
@testable import DecampUI

/// Since macOS 27.3, Decamp can be allowed to control all apps, only some, or none.
struct AccessTests {
    private let mail = TargetApp(pid: 1, name: "Mail", isAccessory: false)
    private let notes = TargetApp(pid: 2, name: "Notes", isAccessory: false)
    private let helper = TargetApp(pid: 3, name: "Helper", isAccessory: true)

    @Test func noAppRefusingMeansAccessToAll() {
        #expect(Access(isTrusted: true, apps: [mail, notes, helper], refused: []) == .all)
        #expect(Access(isTrusted: false, apps: [], refused: []) == .none)
    }

    /// macOS still answers "trusted" here, which used to hide Mail's windows without a word.
    @Test func oneAppRefusingIsPartialAccess() {
        #expect(Access(isTrusted: true, apps: [mail, notes, helper], refused: [mail, helper]) == .some(refused: [mail]))
    }

    @Test func everyAppRefusingIsNoAccess() {
        #expect(Access(isTrusted: true, apps: [mail, notes, helper], refused: [mail, notes]) == .none)
    }

    /// Menu bar apps rarely have windows, so one refusing isn't worth a warning.
    @Test func onlyMenuBarAppsRefusingIsAccessToAll() {
        #expect(Access(isTrusted: true, apps: [mail, helper], refused: [helper]) == .all)
    }

    /// Fails either way if the two are mixed up: with permission, or without it as on GitHub.
    @MainActor @Test func aRefusalIsToldFromAnAppWithNoWindows() throws {
        let finder = try #require(NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first)
        let app = TargetApp(pid: finder.processIdentifier, name: "Finder", isAccessory: false)
        let survey = WindowMover.survey(displays: Display.connected(), apps: [app])
        #expect(survey.refused == (AXIsProcessTrusted() ? [] : [app]))
    }

    @MainActor @Test func thePanelNamesTheAppsItCannotMove() {
        func notice(_ names: String...) -> String? {
            let refused = names.enumerated().map { TargetApp(pid: Int32($0.offset), name: $0.element, isAccessory: false) }
            return DecampModel(sample: [], windows: [], access: .some(refused: refused)).accessNotice
        }
        #expect(notice("Notes", "Mail") == "Decamp isn’t allowed to move Mail and Notes.")
        #expect(notice("Notes", "Mail", "Xcode") == "Decamp isn’t allowed to move Mail, Notes and 1 other app.")
        #expect(notice("Notes", "Mail", "Xcode", "Zed") == "Decamp isn’t allowed to move Mail, Notes and 2 other apps.")
        #expect(DecampModel(sample: [], windows: []).accessNotice == nil)
    }

    @MainActor @Test func theChosenStepsAreStillThereWhenThePanelOpensAgain() {
        let model = DecampModel(sample: [], windows: [], access: .none)
        #expect(model.accessChoice == nil)
        model.choose(.chosenApps)
        model.toggleExplanation()
        model.open()
        #expect(model.accessChoice == .chosenApps)
        #expect(!model.explainsAccess)
        #expect(!model.isSettingUp)
    }
}
