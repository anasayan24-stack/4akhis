import Foundation

public enum Qibla {
    public static func bearing(latitude: Double, longitude: Double) -> Double? {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180 else { return nil }
        let rad = Double.pi / 180
        let a = latitude * rad, b = 21.4225 * rad
        let d = (39.8262 - longitude) * rad
        let y = sin(d) * cos(b)
        let x = cos(a) * sin(b) - sin(a) * cos(b) * cos(d)
        guard hypot(x, y) > 1e-12 else { return nil }
        return (atan2(y, x) / rad + 360).truncatingRemainder(dividingBy: 360)
    }
}
