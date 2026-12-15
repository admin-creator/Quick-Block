import Foundation
import LocalAuthentication
import UIKit

struct DeviceStatusReport {
    let facts: [StatusFact]
    let findings: [Finding]
}

/// Reports only what public iOS APIs expose. It does not look at other apps or scan for malware.
@MainActor
enum DeviceStatusChecker {
    static func run(authorization: ScanAuthorization) async throws -> DeviceStatusReport {
        try authorization.consume(kind: .deviceStatus, subject: "device")

        var facts: [StatusFact] = []
        var findings: [Finding] = []

        facts.append(StatusFact(nameKey: "fact.iosVersion", value: UIDevice.current.systemVersion))

        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            facts.append(StatusFact(nameKey: "fact.passcode", valueKey: "value.set"))
        } else if error?.code == LAError.Code.passcodeNotSet.rawValue {
            facts.append(StatusFact(nameKey: "fact.passcode", valueKey: "value.notSet"))
            findings.append(Finding(code: .noPasscode, severity: .warning))
        } else {
            facts.append(StatusFact(nameKey: "fact.passcode", valueKey: "value.unknown"))
        }

        let biometrics = LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        facts.append(StatusFact(nameKey: "fact.biometrics", valueKey: biometrics ? "value.available" : "value.notAvailable"))

        let captured = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .contains { $0.traitCollection.sceneCaptureState == .active }
        facts.append(StatusFact(nameKey: "fact.screenCapture", valueKey: captured ? "value.yes" : "value.no"))
        if captured { findings.append(Finding(code: .screenCaptured, severity: .warning)) }

        facts.append(StatusFact(nameKey: "fact.lowPower",
                                valueKey: ProcessInfo.processInfo.isLowPowerModeEnabled ? "value.on" : "value.off"))

        let safari = await SafariExtension.status()
        facts.append(StatusFact(nameKey: "fact.safariExtension", valueKey: safari.key))

        return DeviceStatusReport(facts: facts, findings: findings)
    }
}
