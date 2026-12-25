import Foundation

enum AppLinks {
    static let githubRepo = "https://github.com/KaltsitEsperantor/DeepSeek-Meter"
    static let githubReleasesAPI = "https://api.github.com/repos/KaltsitEsperantor/DeepSeek-Meter/releases/latest"
    static let loginURL = "https://platform.deepseek.com/sign_in"
    static let topUpURL = "https://platform.deepseek.com/top_up"
}

enum AppInfo {
    static var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
    }
}
