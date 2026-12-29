import Foundation

enum PrayerMethod: String, CaseIterable, Codable, Identifiable, Hashable {
    case mwl = "Muslim World League", diyanet = "Diyanet (Winkel)", egypt = "Ägyptische Methode", isna = "ISNA"
    var id: String { rawValue }
    var angles: (Double, Double) {
        switch self {
        case .mwl: return (18,17)
        case .diyanet: return (18,17)
        case .egypt: return (19.5,17.5)
        case .isna: return (15,15)
        }
    }
}
enum PrayerMath {
    static func qibla(latitude: Double, longitude: Double) -> Double? {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180 else { return nil }
        let r = Double.pi / 180, a = latitude*r, b = 21.4225*r, d = (39.8262-longitude)*r
        let y = sin(d)*cos(b), x = cos(a)*sin(b)-sin(a)*cos(b)*cos(d)
        guard hypot(x,y) > 1e-12 else { return nil }
        return (atan2(y,x)/r+360).truncatingRemainder(dividingBy: 360)
    }
    // Approximate solar calculations using fractional-year NOAA equations. Dates are constructed
    // with absolute instants relative to local midnight, with timezone offset at noon.
    // Twilight-angle fraction of the night is used when twilight is absent/too long.
    static func schedule(date: Date, latitude: Double, longitude: Double, method: PrayerMethod, hanafi: Bool, offset: Int = 0, calendar: Calendar = .current) -> [PrayerTime] {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) < 89, abs(longitude) <= 180,
              let day = calendar.ordinality(of: .day, in: .year, for: date),
              let noonDate = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) else { return [] }
        let gamma = 2*Double.pi/365*(Double(day)-1)
        let eq = 229.18*(0.000075+0.001868*cos(gamma)-0.032077*sin(gamma)-0.014615*cos(2*gamma)-0.040849*sin(2*gamma))
        let dec = 0.006918-0.399912*cos(gamma)+0.070257*sin(gamma)-0.006758*cos(2*gamma)+0.000907*sin(2*gamma)-0.002697*cos(3*gamma)+0.00148*sin(3*gamma)
        let r = Double.pi/180, lat = latitude*r
        let zone = Double(calendar.timeZone.secondsFromGMT(for: noonDate))/60
        let solarNoon = 720-4*longitude-eq+zone
        func hourAngle(_ altitude: Double) -> Double? {
            let v = (sin(altitude*r)-sin(lat)*sin(dec))/(cos(lat)*cos(dec))
            return abs(v) <= 1 ? acos(v)/r*4 : nil
        }
        guard let riseAngle = hourAngle(-0.833) else { return [] }
        let rise = solarNoon-riseAngle, sunset = solarNoon+riseAngle
        let night = 1440-2*riseAngle
        let angles = method.angles
        let fajrInterval = min(hourAngle(-angles.0).map { $0-riseAngle } ?? .infinity, night*angles.0/60)
        let ishaInterval = min(hourAngle(-angles.1).map { $0-riseAngle } ?? .infinity, night*angles.1/60)
        let asrAltitude = atan(1/(Double(hanafi ? 2 : 1)+tan(abs(lat-dec))))/r
        guard let asrAngle = hourAngle(asrAltitude) else { return [] }
        let minutes: [(Prayer, Double)] = [(.fajr,rise-fajrInterval),(.dhuhr,solarNoon+2),(.asr,solarNoon+asrAngle),(.maghrib,sunset),(.isha,sunset+ishaInterval)]
        return minutes.map { p,m in
            PrayerTime(prayer: p, time: noonDate.addingTimeInterval((m-720+Double(offset))*60))
        }
    }
}
