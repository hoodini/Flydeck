import Foundation

/// A Mac found on the local network that has Screen Sharing turned on.
struct DiscoveredMac: Identifiable, Equatable {
    var id: String { "\(host):\(port)" }
    var name: String
    var host: String
    var port: Int
}

/// Finds Macs on the same Wi-Fi automatically, so nobody has to type an IP address.
/// Macs with Screen Sharing on announce a service called "_rfb._tcp" through Bonjour
/// (Apple's zero-setup discovery on local networks). Away from home, over a VPN,
/// discovery does not apply and the address is typed once.
final class MacDiscovery: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    @Published private(set) var macs: [DiscoveredMac] = []

    private let browser = NetServiceBrowser()
    private var resolving: [NetService] = []

    func start() {
        #if DEBUG
        // Screenshots: show invented Macs ("name|host,name|host"), never the real ones on this network.
        if let names = UserDefaults.standard.string(forKey: "demoNearbyMacs") {
            macs = names.split(separator: ",").map {
                let parts = $0.split(separator: "|").map(String.init)
                return DiscoveredMac(name: parts[0], host: parts.last ?? "", port: 5900)
            }
            return
        }
        #endif
        browser.delegate = self
        browser.searchForServices(ofType: "_rfb._tcp.", inDomain: "local.")
    }

    func stop() {
        browser.stop()
        resolving.forEach { $0.stop() }
        resolving.removeAll()
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        resolving.append(service)
        service.resolve(withTimeout: 5)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        macs.removeAll { $0.name == service.name }
        resolving.removeAll { $0 === service }
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let rawHost = sender.hostName else { return }
        let host = rawHost.hasSuffix(".") ? String(rawHost.dropLast()) : rawHost
        let found = DiscoveredMac(name: sender.name, host: host, port: sender.port > 0 ? sender.port : 5900)
        if !macs.contains(found) {
            macs.removeAll { $0.name == found.name }
            macs.append(found)
        }
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        resolving.removeAll { $0 === sender }
    }
}
