import CoreLocation

extension CLLocationManager {
    func requestAlwaysAuthorizationIfUndecided() {
        switch authorizationStatus {
        case .notDetermined, .authorizedWhenInUse:
            requestAlwaysAuthorization()
        default:
            break
        }
    }
}
