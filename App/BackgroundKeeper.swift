import CoreLocation

/// Keeps the app awake while the phone is locked by holding a coarse location session.
/// The location itself is never read, saved or sent.
@Observable
final class BackgroundKeeper: NSObject, CLLocationManagerDelegate {
    private(set) var isDenied = false

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var isWanted = false

    /// False until someone has answered the location question.
    var isDecided: Bool { manager.authorizationStatus != .notDetermined }

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.distanceFilter = CLLocationDistanceMax
        manager.pausesLocationUpdatesAutomatically = false
        manager.delegate = self
    }

    func start() {
        isWanted = true
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            startIfAllowed()
        }
    }

    func stop() {
        isWanted = false
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
    }

    private func startIfAllowed() {
        let status = manager.authorizationStatus
        isDenied = status == .denied || status == .restricted
        let isHolding = isWanted && (status == .authorizedWhenInUse || status == .authorizedAlways)
        guard isHolding else { return }
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        startIfAllowed()
    }

    // Core Location requires both of these. The session matters here, not the result.
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
}
