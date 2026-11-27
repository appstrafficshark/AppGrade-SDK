
import Foundation

enum AppGradeConstant {

    enum Project {
        static let endpointURL: String = "https://event.appgrade.pro/api/event/external"
    }

    enum SDK {
        /// Sent in the `sdk_version` header. Update before every release, together with the git tag.
        static let version: String = "1.1.0"
    }

}
