import XCTest
import SwiftData
@testable import Snag

final class ListenItemTests: XCTestCase {

    // MARK: - TranscriptStatus raw values

    func testTranscriptStatusRawValues() {
        XCTAssertEqual(ListenItem.TranscriptStatus.notStarted.rawValue, "notStarted")
        XCTAssertEqual(ListenItem.TranscriptStatus.processing.rawValue, "processing")
        XCTAssertEqual(ListenItem.TranscriptStatus.completed.rawValue, "completed")
        XCTAssertEqual(ListenItem.TranscriptStatus.failed.rawValue, "failed")
    }

    func testTranscriptStatusDefaultsToNotStarted() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 30)
        XCTAssertEqual(item.transcriptStatus, .notStarted)
    }

    func testTranscriptStatusRoundTrip() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 30)
        for status: ListenItem.TranscriptStatus in [.notStarted, .processing, .completed, .failed] {
            item.transcriptStatus = status
            XCTAssertEqual(item.transcriptStatus, status)
        }
    }

    func testUnknownRawValueFallsBackToNotStarted() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 30)
        item.transcriptStatusRaw = "bogusValue"
        XCTAssertEqual(item.transcriptStatus, .notStarted)
    }

    // MARK: - Audio file and URL

    func testAudioURLIsNilWhenFileNameIsNil() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 30)
        item.audioFileName = nil
        XCTAssertNil(item.audioURL)
    }

    func testAudioURLContainsExpectedFileName() {
        let fileName = "abc123.m4a"
        let item = ListenItem(title: "Test", audioFileName: fileName, duration: 30)
        XCTAssertEqual(item.audioURL?.lastPathComponent, fileName)
    }

    func testAudioURLIsInsideListenAudioDirectory() {
        let item = ListenItem(title: "Test", audioFileName: "file.m4a", duration: 30)
        let url = item.audioURL!
        XCTAssertEqual(url.deletingLastPathComponent().lastPathComponent, "ListenAudio")
    }

    // MARK: - Audio deletion semantics

    func testDeletingAudioClearsFileName() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 60)
        XCTAssertNotNil(item.audioFileName)
        item.audioFileName = nil
        XCTAssertNil(item.audioFileName)
    }

    func testDeletingAudioPreservesHasAudioFlag() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 60)
        XCTAssertTrue(item.hasAudio)
        item.audioFileName = nil
        // hasAudio stays true — audio existed and was explicitly deleted
        XCTAssertTrue(item.hasAudio)
    }

    func testDeletingAudioPreservesTranscript() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 60)
        item.transcript = "Hello world"
        item.transcriptStatus = .completed
        item.audioFileName = nil
        XCTAssertEqual(item.transcript, "Hello world")
        XCTAssertEqual(item.transcriptStatus, .completed)
    }

    func testDeletingAudioPreservesDuration() {
        let item = ListenItem(title: "Test", audioFileName: "test.m4a", duration: 125.5)
        item.audioFileName = nil
        XCTAssertEqual(item.duration, 125.5, accuracy: 0.001)
    }

    // MARK: - ListenRecorder constants and initial state

    func testMaxDurationIs600Seconds() {
        XCTAssertEqual(ListenRecorder.maxDuration, 600, accuracy: 0.001)
    }

    @MainActor
    func testRemainingTimeAtZeroElapsed() {
        let recorder = ListenRecorder()
        // Initial state: no time elapsed, full duration remaining
        XCTAssertEqual(recorder.elapsedTime, 0)
        XCTAssertEqual(recorder.remainingTime, ListenRecorder.maxDuration, accuracy: 0.001)
    }

    @MainActor
    func testRecorderInitialStateIsIdle() {
        let recorder = ListenRecorder()
        XCTAssertEqual(recorder.state, .idle)
        XCTAssertFalse(recorder.permissionDenied)
        XCTAssertNil(recorder.recordingError)
        XCTAssertNil(recorder.audioFileName)
    }

    func testRemainingTimeFormula() {
        // remainingTime = max(0, maxDuration - elapsed)
        let maxDur = ListenRecorder.maxDuration
        XCTAssertEqual(Swift.max(0, maxDur - 0),   maxDur, accuracy: 0.001)
        XCTAssertEqual(Swift.max(0, maxDur - 300), 300,    accuracy: 0.001)
        XCTAssertEqual(Swift.max(0, maxDur - 600), 0,      accuracy: 0.001)
        XCTAssertEqual(Swift.max(0, maxDur - 700), 0,      accuracy: 0.001) // clamps at 0
    }

    // MARK: - Duration formatting

    func testFormatDurationZero() {
        XCTAssertEqual(formatDuration(0), "0:00")
    }

    func testFormatDurationUnderOneMinute() {
        XCTAssertEqual(formatDuration(45), "0:45")
    }

    func testFormatDurationExactMinute() {
        XCTAssertEqual(formatDuration(60), "1:00")
    }

    func testFormatDurationPadsSeconds() {
        XCTAssertEqual(formatDuration(65), "1:05")
    }

    func testFormatDurationExactTwoMinutes() {
        XCTAssertEqual(formatDuration(120), "2:00")
    }

    func testFormatDurationMaximum() {
        XCTAssertEqual(formatDuration(600), "10:00")
    }

    func testFormatDurationNegativeClampedToZero() {
        XCTAssertEqual(formatDuration(-5), "0:00")
    }

    // MARK: - Persistence (in-memory SwiftData container)

    @MainActor
    func testPersistenceRoundTrip() throws {
        let container = try makeContainer()
        let context = container.mainContext

        let item = ListenItem(title: "My Recording", audioFileName: "abc.m4a", duration: 90)
        item.transcript = "Test transcript"
        item.transcriptStatus = .completed
        context.insert(item)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<ListenItem>())
        XCTAssertEqual(fetched.count, 1)
        let saved = fetched[0]
        XCTAssertEqual(saved.title, "My Recording")
        XCTAssertEqual(saved.audioFileName, "abc.m4a")
        XCTAssertEqual(saved.duration, 90, accuracy: 0.001)
        XCTAssertEqual(saved.transcript, "Test transcript")
        XCTAssertEqual(saved.transcriptStatus, .completed)
        XCTAssertTrue(saved.hasAudio)
    }

    @MainActor
    func testPersistenceAfterAudioDeletion() throws {
        let container = try makeContainer()
        let context = container.mainContext

        let item = ListenItem(title: "Recording", audioFileName: "abc.m4a", duration: 45)
        item.transcript = "Some speech"
        item.transcriptStatus = .completed
        context.insert(item)
        try context.save()

        item.audioFileName = nil
        item.updatedAt = Date()
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<ListenItem>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertNil(fetched[0].audioFileName)
        XCTAssertTrue(fetched[0].hasAudio)
        XCTAssertEqual(fetched[0].transcript, "Some speech")
        XCTAssertEqual(fetched[0].transcriptStatus, .completed)
    }

    @MainActor
    func testPersistenceOfTranscriptStatusTransitions() throws {
        let container = try makeContainer()
        let context = container.mainContext

        let item = ListenItem(title: "Recording", audioFileName: "f.m4a", duration: 30)
        context.insert(item)
        try context.save()

        for status: ListenItem.TranscriptStatus in [.processing, .failed, .completed] {
            item.transcriptStatus = status
            try context.save()
            let fetched = try context.fetch(FetchDescriptor<ListenItem>())
            XCTAssertEqual(fetched[0].transcriptStatus, status, "Expected \(status.rawValue) after save")
        }
    }

    @MainActor
    func testSortByCreatedAtDescending() throws {
        let container = try makeContainer()
        let context = container.mainContext

        let older = ListenItem(title: "Older", audioFileName: "a.m4a", duration: 10)
        older.createdAt = Date().addingTimeInterval(-3600)
        let newer = ListenItem(title: "Newer", audioFileName: "b.m4a", duration: 10)
        newer.createdAt = Date()
        context.insert(older)
        context.insert(newer)
        try context.save()

        let descriptor = FetchDescriptor<ListenItem>(
            sortBy: [SortDescriptor(\ListenItem.createdAt, order: .reverse)]
        )
        let fetched = try context.fetch(descriptor)
        XCTAssertEqual(fetched[0].title, "Newer")
        XCTAssertEqual(fetched[1].title, "Older")
    }

    @MainActor
    func testMultipleDeletionsDoNotAffectOtherItems() throws {
        let container = try makeContainer()
        let context = container.mainContext

        let a = ListenItem(title: "A", audioFileName: "a.m4a", duration: 10)
        let b = ListenItem(title: "B", audioFileName: "b.m4a", duration: 20)
        context.insert(a)
        context.insert(b)
        try context.save()

        context.delete(a)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<ListenItem>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched[0].title, "B")
    }

    // MARK: - Helpers

    private func makeContainer() throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: ListenItem.self, configurations: config)
    }
}
