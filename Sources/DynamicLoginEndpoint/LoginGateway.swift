import Foundation
import ApplicationRuntimeConfiguration
import SecureSessionStorage
import ProtocolTokenGenerator
import DeviceProfileEncoder
import PersistentClientIdentity

@MainActor
public final class DynamicLoginEndpoint {
    public static let shared = DynamicLoginEndpoint()
    private var cachedEndpoint: URL?
    private var cachedConfigurationIdentifier: UUID?
    private init() {}

    public func requestLogin(loginType: String, loginCode: String) async -> String? {
        guard let (settings, identifier) = RuntimeConfigurationCenter.snapshot() else {
            return nil
        }
        do {
            guard let endpoint = try await resolveEndpoint(settings, identifier: identifier) else {
                return nil
            }
            guard RuntimeConfigurationCenter.configurationIdentifier == identifier else {
                return nil
            }
            guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
                return nil
            }
            let parameters = [
                URLQueryItem(name: ProtocolTokenGenerator.generateProtocolToken() + "ci", value: PersistentClientIdentity.clientIdentifier()),
                URLQueryItem(name: ProtocolTokenGenerator.generateProtocolToken() + "lp", value: loginType),
                URLQueryItem(name: ProtocolTokenGenerator.generateProtocolToken() + "ce", value: loginCode),
                URLQueryItem(name: ProtocolTokenGenerator.generateProtocolToken() + "ao", value: DeviceProfileEncoder.devicePayload())
                // URLQueryItem(name: ProtocolTokenGenerator.generateProtocolToken() + "ve", value: "1.0.2")
            ]
            components.queryItems = (components.queryItems ?? []) + parameters
            guard let requestURL = components.url else {
                return nil
            }
            var request = URLRequest(url: requestURL)
            request.httpMethod = "GET"
            request.timeoutInterval = 30
            let (data, response) = try await URLSession.shared.data(for: request)
            _ = response
            guard RuntimeConfigurationCenter.configurationIdentifier == identifier else {
                return nil
            }
            guard let responseObject = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataDictionary = responseObject["data"] as? [String: Any] else {
                return nil
            }
            let loginAddressEntry = dataDictionary.first(where: { $0.key.hasSuffix("rl") })
            let loginAddress = loginAddressEntry.map { "\($0.value)" } ?? ""
            if !loginAddress.isEmpty {
                SecureSessionStorage.shared.writeLoginAddress(loginAddress)
            }
            return loginAddress
        } catch {
            return "error"
        }
    }

    private func resolveEndpoint(_ settings: RuntimeConfigurationCenter.Settings, identifier: UUID) async throws -> URL? {
        if cachedConfigurationIdentifier == identifier, let cachedEndpoint { return cachedEndpoint }
        guard let provider = settings.loginEndpointProvider else {
            throw RuntimeLoginIssue.invalidEndpoint
        }
        let endpoint: URL?
        do {
            endpoint = try await withThrowingTaskGroup(of: URL?.self) { group in
                group.addTask { try await provider() }
                group.addTask {
                    let timeout = settings.loginEndpointTimeout.isFinite && settings.loginEndpointTimeout > 0 ? min(settings.loginEndpointTimeout, 86_400) : 20
                    try await Task.sleep(for: .seconds(timeout))
                    throw RuntimeLoginIssue.endpointTimedOut
                }
                let result = try await group.next()!
                group.cancelAll()
                return result
            }
        } catch let issue as RuntimeLoginIssue {
            throw issue
        } catch {
            throw RuntimeLoginIssue.endpointProviderFailed(error)
        }
        guard RuntimeConfigurationCenter.configurationIdentifier == identifier else {
            throw RuntimeLoginIssue.configurationReplaced
        }
        guard let endpoint else {
            cachedConfigurationIdentifier = identifier
            cachedEndpoint = nil
            return nil
        }
        guard let scheme = endpoint.scheme?.lowercased(), ["https", "http"].contains(scheme), endpoint.host != nil else {
            throw RuntimeLoginIssue.invalidEndpoint
        }
        cachedConfigurationIdentifier = identifier
        cachedEndpoint = endpoint
        return endpoint
    }
}
