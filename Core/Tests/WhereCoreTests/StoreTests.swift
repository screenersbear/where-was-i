import Foundation
import XCTest
@testable import WhereCore

/// Progress must never be lost: these mimic a reinstall, a damaged file and a restore.
final class StoreTests: XCTestCase {
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func sample() -> SavedData {
        var data = SavedData()
        data.lastPackID = "demo"
        data.games["demo"] = GameProgress(day: 3, done: ["river-1"], active: ["river-2"], stats: ["boat": "Rowboat"])
        return data
    }

    func testSurvivesANewStore() throws {
        try ProgressStore(folder: folder).save(sample())
        let (loaded, source) = ProgressStore(folder: folder).load()
        XCTAssertEqual(source, .main)
        XCTAssertEqual(loaded.games["demo"]?.active, ["river-2"])
        XCTAssertEqual(loaded.lastPackID, "demo")
    }

    func testDamagedFileFallsBackToBackup() throws {
        let store = ProgressStore(folder: folder)
        try store.save(sample())
        try Data("not json".utf8).write(to: store.mainFile)
        let (loaded, source) = ProgressStore(folder: folder).load()
        guard case .backup = source else { return XCTFail("expected a backup, got \(source)") }
        XCTAssertEqual(loaded.games["demo"]?.day, 3)
    }

    func testUnreadableSaveIsKeptAside() throws {
        let store = ProgressStore(folder: folder)
        let future = Data(#"{"version": 9, "games": "a newer shape"}"#.utf8)
        try future.write(to: store.mainFile)
        let (_, source) = store.load()
        XCTAssertEqual(source, .fresh)
        XCTAssertEqual(store.setAside.count, 1)
        try store.save(SavedData())   // the fresh start writes over progress.json...
        let kept = try Data(contentsOf: store.setAside[0])
        XCTAssertEqual(kept, future)  // ...but the unreadable save is still there, word for word
        for i in 0..<30 { try store.backUp(Data("{}".utf8), now: Date().addingTimeInterval(Double(i) * 600)) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.setAside[0].path))   // rotation never touches it
    }

    func testMirrorIsLastResort() throws {
        var mirrored: Data?
        let store = ProgressStore(folder: folder)
        store.mirror = { mirrored = $0 }
        try store.save(sample())
        try FileManager.default.removeItem(at: store.folder)
        let fresh = ProgressStore(folder: folder)
        fresh.mirrorLoad = { mirrored }
        let (loaded, source) = fresh.load()
        XCTAssertEqual(source, .mirror)
        XCTAssertEqual(loaded.games["demo"]?.done, ["river-1"])
    }

    func testBackupsRollAndRestoreKeepsCurrent() throws {
        let store = ProgressStore(folder: folder)
        store.keepBackups = 3
        var data = sample()
        for i in 0..<6 {
            data.games["demo"]?.day = i + 1
            try store.save(data, now: Date(timeIntervalSince1970: TimeInterval(1_000_000 + i * 600)))
        }
        XCTAssertEqual(store.backups().count, 3)
        let oldest = try XCTUnwrap(store.backups().last)
        let restored = try store.restore(from: oldest)
        XCTAssertEqual(restored.games["demo"]?.day, 4)
        XCTAssertEqual(store.load().0.games["demo"]?.day, 4)
    }

    func testFlagsWaitUntilSent() async throws {
        let file = folder.appendingPathComponent("flags.json")
        let queue = FlagQueue(file: file)
        try queue.add(Flag(packID: "demo", page: "Home", category: "Wrong info", note: "x", appVersion: "1"))
        let none = await queue.sendAll { _ in false }
        XCTAssertEqual(none, 0)
        XCTAssertEqual(FlagQueue(file: file).waiting.count, 1)
        let one = await queue.sendAll { _ in true }
        XCTAssertEqual(one, 1)
        XCTAssertEqual(FlagQueue(file: file).waiting.count, 0)
    }
}
