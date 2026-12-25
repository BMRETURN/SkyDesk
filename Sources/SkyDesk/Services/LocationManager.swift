import Foundation
import CoreLocation

/// Lightweight optional CoreLocation helper. Never blocks app launch or demands permission up front.
public final class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var completion: ((Result<City, Error>) -> Void)?

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    public func requestCurrentCity(completion: @escaping (Result<City, Error>) -> Void) {
        self.completion = completion
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            completion(.failure(NSError(domain: "SkyDeskLocation", code: 1, userInfo: [NSLocalizedDescriptionKey: "未开启定位权限，请手动选择城市或在系统设置中开启"])))
            self.completion = nil
            return
        }
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.first else { return }
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(loc) { [weak self] placemarks, _ in
            let pm = placemarks?.first
            let locality = pm?.locality ?? pm?.administrativeArea ?? "当前位置"
            let country = pm?.country ?? "本地"
            let tz = pm?.timeZone?.identifier ?? TimeZone.current.identifier
            let city = City(
                id: "current_gps",
                nameCN: locality,
                nameEN: locality,
                region: country,
                latitude: loc.coordinate.latitude,
                longitude: loc.coordinate.longitude,
                timeZoneIdentifier: tz
            )
            self?.completion?(.success(city))
            self?.completion = nil
        }
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        completion?(.failure(error))
        completion = nil
    }
}
