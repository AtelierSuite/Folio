import Foundation
import SwiftData
import Testing
@testable import Planner

@MainActor
struct NoteIndexStoreTests {
    private let event = NoteLinkEvent(
        eventKey: "event-1", calendarIdentifier: "work", title: "Standup", dayKey: "2026-10-31"
    )
    private let other = NoteLinkEvent(
        eventKey: "event-2", calendarIdentifier: "work", title: "Review", dayKey: "2026-11-01"
    )

    @Test func linksANoteToSeveralEvents() {
        let store = NoteIndexStore.inMemory()
        store.link(notePath: "a.md", in: "icloud", to: event)
        store.link(notePath: "a.md", in: "icloud", to: other)
        store.link(notePath: "a.md", in: "icloud", to: event)
        #expect(Set(store.links(in: "icloud").map(\.event)) == [event, other])
        #expect(store.links(in: "device").isEmpty)
    }

    @Test func keepsTheNewestOfDuplicatedLinks() {
        let store = NoteIndexStore.inMemory()
        let renamed = NoteLinkEvent(
            eventKey: "event-1", calendarIdentifier: "work", title: "Daily Standup", dayKey: "2026-10-31"
        )
        store.context.insert(NoteLinkRecord(location: "icloud", notePath: "a.md", event: event, linkedAt: .distantPast))
        store.context.insert(NoteLinkRecord(location: "icloud", notePath: "a.md", event: renamed, linkedAt: .now))
        store.context.insert(NoteLinkRecord(location: "icloud", notePath: "a.md", event: other, linkedAt: .now))
        store.save()
        #expect(Set(store.links(in: "icloud").map(\.event)) == [renamed, other])
        #expect(store.links(in: "icloud").count == 2)
    }

    @Test func copiesLinksToANewLocation() {
        let store = NoteIndexStore.inMemory()
        store.link(notePath: "a.md", in: "device", to: event, at: .distantPast)
        store.link(notePath: "gone.md", in: "device", to: other)
        store.copyLinks(from: "device", to: "icloud", paths: ["a.md": "a 2.md"])
        #expect(store.links(in: "icloud") == [NoteLink(notePath: "a 2.md", event: event, linkedAt: .distantPast)])
        #expect(store.links(in: "device").count == 2)
    }

    @Test func unlinksANoteFromOneEvent() {
        let store = NoteIndexStore.inMemory()
        store.link(notePath: "a.md", in: "icloud", to: event)
        store.link(notePath: "a.md", in: "icloud", to: other)
        #expect(store.unlink(notePath: "a.md", from: "event-1", in: "icloud").map(\.event) == [event])
        #expect(store.links(in: "icloud").map(\.event) == [other])
    }

    @Test func unlinksByNoteOrEventAndFollowsRenames() {
        let store = NoteIndexStore.inMemory()
        store.link(notePath: "a.md", in: "icloud", to: event)
        store.moveLinks(from: "a.md", to: "b.md", in: "icloud")
        #expect(store.links(in: "icloud").map(\.notePath) == ["b.md"])
        #expect(store.unlink(eventKey: "event-1", in: "icloud").map(\.notePath) == ["b.md"])
        #expect(store.links(in: "icloud").isEmpty)
    }

    @Test func remembersFilesAndForgetsMissingOnes() {
        let store = NoteIndexStore.inMemory()
        let state = NoteFileState(modifiedDate: .now, isTrashed: false, referencedNames: ["cat.png"])
        store.recordFile("a.md", in: "icloud", state: state)
        store.recordFile("b.md", in: "icloud", state: state)
        store.keepFiles(["a.md"], in: "icloud")
        #expect(store.fileStates(in: "icloud") == ["a.md": state])
    }

    @Test func remembersWhenSomethingWentMissing() {
        let store = NoteIndexStore.inMemory()
        let first = Date(timeIntervalSince1970: 100)
        #expect(store.markMissing("event:1", at: first) == first)
        #expect(store.markMissing("event:1", at: .now) == first)
        store.clearMissing(withPrefix: "event:", except: [])
        #expect(store.markMissing("event:1", at: .now) != first)
    }
}
