import XCTest
@testable import FourAkhis

final class CoreTests:XCTestCase {
    private var calendar:Calendar {
        var c=Calendar(identifier:.gregorian);c.timeZone=TimeZone(identifier:"Europe/Berlin")!;return c
    }
    func testQibla() throws {
        XCTAssertEqual(try XCTUnwrap(PrayerMath.qibla(latitude:48.1374,longitude:11.5755)),129,accuracy:3)
        XCTAssertNil(PrayerMath.qibla(latitude:100,longitude:11))
        XCTAssertNil(PrayerMath.qibla(latitude:21.4225,longitude:39.8262))
    }
    func testCompassShortestArc() {
        XCTAssertEqual(CompassMotion.shortestDelta(from:359,to:1), 2, accuracy:0.0001)
        XCTAssertEqual(CompassMotion.shortestDelta(from:1,to:359), -2, accuracy:0.0001)
        XCTAssertEqual(CompassMotion.shortestDelta(from:721,to:359), -2, accuracy:0.0001)
        XCTAssertEqual(CompassMotion.shortestDelta(from:-1,to:1), 2, accuracy:0.0001)
        XCTAssertEqual(CompassMotion.shortestDelta(from:0,to:.infinity), 0)
    }
    func testCompassAlignmentHysteresis() {
        XCTAssertTrue(CompassMotion.aligned(previous:false,relativeAngle:357,accuracy:5))
        XCTAssertFalse(CompassMotion.aligned(previous:false,relativeAngle:7,accuracy:5))
        XCTAssertTrue(CompassMotion.aligned(previous:true,relativeAngle:7,accuracy:5))
        XCTAssertFalse(CompassMotion.aligned(previous:true,relativeAngle:11,accuracy:5))
        XCTAssertFalse(CompassMotion.aligned(previous:true,relativeAngle:1,accuracy:18))
        XCTAssertFalse(CompassMotion.aligned(previous:true,relativeAngle:1,accuracy:nil))
    }
    func testWinterAndSummerPrayerOrdering() throws {
        for month in [1,6] {
            let day=try XCTUnwrap(calendar.date(from:DateComponents(year:2027,month:month,day:15)))
            let normal=PrayerMath.schedule(date:day,latitude:48.1374,longitude:11.5755,method:.mwl,hanafi:false,calendar:calendar)
            let hanafi=PrayerMath.schedule(date:day,latitude:48.1374,longitude:11.5755,method:.mwl,hanafi:true,calendar:calendar)
            XCTAssertEqual(normal.count,5);XCTAssertEqual(hanafi.count,5)
            XCTAssertEqual(normal.map(\.time),normal.map(\.time).sorted())
            if normal.count==5 && hanafi.count==5 { XCTAssertGreaterThan(hanafi[2].time,normal[2].time) }
        }
    }
    func testDSTAndOffsets() throws {
        let c=calendar
        let date=try XCTUnwrap(c.date(from:DateComponents(year:2027,month:3,day:28)))
        let normal=PrayerMath.schedule(date:date,latitude:48.1374,longitude:11.5755,method:.mwl,hanafi:true,calendar:c)
        let offset=PrayerMath.schedule(date:date,latitude:48.1374,longitude:11.5755,method:.mwl,hanafi:true,offset:5,calendar:c)
        XCTAssertEqual(normal.count,5); XCTAssertEqual(offset.count,5)
        for (a,b) in zip(normal,offset) { XCTAssertEqual(b.time.timeIntervalSince(a.time),300,accuracy:0.1) }
        XCTAssertEqual(DayKey.make(date,calendar:c),"2027-03-28")
    }
    func testWidgetAllowlist() {
        for phrase in NeutralImpulses.phrases {
            XCTAssertFalse(phrase.lowercased().contains("allah"))
            XCTAssertFalse(phrase.lowercased().contains("mohammed"))
        }
        let date=Date()
        let snapshot=WidgetSnapshot(approvedIndices:[999],approvedAt:date)
        XCTAssertEqual(snapshot.impulse(on:date),NeutralImpulses.phrases[0])
        let later=calendar.date(byAdding:.day,value:8,to:date)!
        XCTAssertEqual(snapshot.impulse(on:later),NeutralImpulses.phrases[1])
    }
    func testLanguageListAndWavHeader() {
        XCTAssertEqual(Set(SourceLanguage.allCases.map(\.code)).count,10)
        let d=PCMChunks.wav(Data(repeating:0,count:32000),rate:16000)
        XCTAssertEqual(d.count,32044)
        XCTAssertEqual(String(data:d.prefix(4),encoding:.ascii),"RIFF")
    }
}

final class SourceTests: XCTestCase {
    func testArabicOnly() {
        XCTAssertTrue(Verse.all[0].matches("فإن مع العسر يسرا"))
        XCTAssertFalse(Verse.all[0].matches("Mit der Schwierigkeit kommt Erleichterung."))
        XCTAssertFalse(Verse.all[0].matches("فإن مع العسر"))
    }
}

final class GuideTests: XCTestCase {
    func testLessons() {
        for p in Prayer.allCases {
            let lessons = Lesson.sequence(p)
            let units = [Prayer.fajr:2, .maghrib:3][p] ?? 4
            XCTAssertEqual(lessons.filter { $0.pose == .down }.count,units*8)
            XCTAssertEqual(lessons.filter { $0.title.contains("Sudschūd") }.count,units*6)
            XCTAssertEqual(lessons.filter { $0.title.contains("Rukūʿ") }.count,units*3)
            XCTAssertEqual(lessons.filter { $0.title.contains("Al-Fātiha ") }.count,units*7)
            XCTAssertEqual(lessons.filter { $0.title.contains("Taschahhud") }.count,units == 2 ? 1 : 2)
            XCTAssertFalse(lessons.contains { $0.ar.isEmpty || $0.de.isEmpty })
        }
        XCTAssertNil(School.unknown.asr)
        XCTAssertEqual(School.hanafi.asr,true)
        XCTAssertEqual(School.maliki.asr,false)
        XCTAssertTrue(CallFile.words(fajr:true).contains("النَّوْمِ"))
        XCTAssertFalse(CallFile.words(fajr:false).contains("النَّوْمِ"))
    }
}

final class RecitationTests: XCTestCase {
    func testRecordingsInAppBundle() throws {
        let resources = Lesson.sequence(.fajr).compactMap { $0.recording }
        XCTAssertEqual(resources.count,16)
        XCTAssertEqual(Set(resources.map { $0.name }).count,8)
        for clip in resources {
            XCTAssertNotNil(Bundle.main.url(forResource:clip.name,withExtension:clip.ext))
        }
    }
}

final class BetaNineTests:XCTestCase {
    func testSplit() {
        let phrase=String(repeating:"مرحبا",count:600)
        let parts=TextService.split(phrase)
        XCTAssertEqual(parts.joined(),phrase)
        XCTAssertTrue(parts.allSatisfy{$0.utf8.count<=480})
    }
    func testAudioConversion(){
        let wav=PCMChunks.wav(Data(repeating:0,count:96000),rate:48000)
        XCTAssertEqual(LocalSamples.decode(wav).count,16000)
        XCTAssertTrue(LocalSamples.decode(Data()).isEmpty)
    }
    func testDialect(){
        XCTAssertEqual(LocalSamples.dialect("السلام عليكم"),"Dialekt unklar")
        XCTAssertTrue(LocalSamples.dialect("شو بدي").contains("Levantinisch"))
    }
}
