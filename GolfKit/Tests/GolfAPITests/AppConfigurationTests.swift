import Foundation
import GolfAPI
import Testing

@Suite struct AppConfigurationTests {
    @Test func readsBaseURLFromInfoPlist() throws {
        let config = try AppConfiguration(
            info: ["GolfAPIBaseURL": "https://sleptsov.dev/golf/"],
            arguments: ["Golf"]
        )
        #expect(config.environment.baseURL.absoluteString == "https://sleptsov.dev/golf/")
    }

    @Test func launchArgumentOverridesInfoPlist() throws {
        let config = try AppConfiguration(
            info: ["GolfAPIBaseURL": "https://sleptsov.dev/golf/"],
            arguments: ["Golf", "-api-base-url", "http://127.0.0.1:8000/golf/"]
        )
        #expect(config.environment.baseURL.absoluteString == "http://127.0.0.1:8000/golf/")
    }

    @Test func missingAddressThrowsInvalidAddress() {
        #expect(throws: APIError.invalidAddress) {
            _ = try AppConfiguration(info: [:], arguments: ["Golf"])
        }
    }

    @Test func addressWithoutHostThrowsInvalidAddress() {
        #expect(throws: APIError.invalidAddress) {
            _ = try AppConfiguration(
                info: ["GolfAPIBaseURL": "http:///golf/"],
                arguments: ["Golf"]
            )
        }
    }
}
