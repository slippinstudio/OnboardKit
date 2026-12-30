import AppKit
import Testing
@testable import OnboardKit

extension OnboardKitTests {
    @Test("Only completed required tasks allow continuation")
    func taskContinuation() {
        let icon = OnboardIcon.system("gear")
        let optional = OnboardTaskItem(id: "optional", icon: icon, title: "Optional", status: .failed)
        let complete = OnboardTaskItem(id: "complete", icon: icon, title: "Complete", status: .completed, isRequired: true)
        let incompleteStatuses: [OnboardTaskStatus] = [
            .pending, .checking, .running(progress: nil), .running(progress: 1), .failed
        ]

        #expect(OnboardStep.tasks(OnboardTasksContent(title: "Tasks", items: [])).canContinue)
        #expect(OnboardStep.tasks(OnboardTasksContent(title: "Tasks", items: [optional])).canContinue)
        #expect(OnboardStep.tasks(OnboardTasksContent(title: "Tasks", items: [complete, optional])).canContinue)

        for status in incompleteStatuses {
            var required = complete
            required.id = "required"
            required.status = status
            let step = OnboardStep.tasks(id: "setup", OnboardTasksContent(
                title: "Tasks", items: [complete, required, optional]
            ), nextButtonTitle: "Proceed")
            #expect(!step.canContinue)
            #expect(step.id == "setup")
            #expect(step.nextButtonTitle == "Proceed")
        }
    }

    @Test("Running progress clamps finite values and treats non-finite values as indeterminate")
    func taskProgress() {
        #expect(OnboardTaskStatus.running(progress: -0.2).clampedProgress == 0)
        #expect(OnboardTaskStatus.running(progress: 0).clampedProgress == 0)
        #expect(OnboardTaskStatus.running(progress: 0.42).clampedProgress == 0.42)
        #expect(OnboardTaskStatus.running(progress: 1.2).clampedProgress == 1)
        for progress in [nil, Double.nan, .infinity, -.infinity] {
            #expect(OnboardTaskStatus.running(progress: progress).clampedProgress == nil)
        }
    }

    @Test("Row models accept a shared original image icon")
    @MainActor
    func originalImageIcons() {
        let image = NSImage(size: NSSize(width: 16, height: 16))
        let icon = OnboardIcon.image(image)
        let highlight = OnboardHighlightItem(id: "feature", icon: icon, title: "Feature", description: "Details")
        let permission = OnboardPermissionItem(
            id: "permission", icon: icon, title: "Permission", description: "Details", status: .checking, onRequest: {}
        )
        let task = OnboardTaskItem(id: "task", icon: icon, title: "Task")

        for rowIcon in [highlight.icon, permission.icon, task.icon] {
            guard case .image(let storedImage) = rowIcon else {
                Issue.record("Expected an image icon")
                continue
            }
            #expect(storedImage === image)
        }
    }
}
