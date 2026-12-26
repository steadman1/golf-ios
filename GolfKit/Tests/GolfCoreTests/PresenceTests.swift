import Foundation
import GolfCore
import GolfTestSupport
import Testing

/// The answers that are not tables, as the real server gave them (`Fixtures/answers.json`).
@Suite struct PresenceTests {
    @Test func theSessionSaysWhoIsPlayingAndWhatIsOut() throws {
        let session: Session = try capturedAnswer("session")
        #expect(session.username == "Player" && session.avatar == "club")
        #expect(session.account == nil && session.tableID == nil)
        #expect(session.draftWindow?.open == true && session.raceWindow?.open == false)
        #expect(session.limitedModes["fog"]?.closesIn == 3600)
    }

    @Test func anAccountCarriesItsNames() throws {
        let session: Session = try capturedAnswer("session") {
            $0["account"] = ["display_name": "Ada", "unique_name": "ada_l"]
        }
        #expect(session.account == Account(displayName: "Ada", uniqueName: "ada_l"))
    }

    @Test func theAvatarsSayWhichCanBeChosen() throws {
        let catalog: AvatarCatalog = try capturedAnswer("avatars")
        #expect(catalog.initial == "club")
        #expect(catalog.avatars.first { $0.id == "tree" }?.icon == "tree.fill")
        #expect(catalog.avatars.contains { !$0.isSelectable }, "Golfbot's own")
    }

    @Test func nothingGoingOn() throws {
        let idle: Presence = try capturedAnswer("idle")
        #expect(idle.queue == .off(notice: nil) && !idle.isPressing)
        #expect(idle.players.map(\.name) == ["Grace"] && idle.invitations.isEmpty)
        #expect(idle.username == "Ada" && idle.unreadNotifications == 0)
    }

    @Test func anInvitationNamesItsHostAndTable() throws {
        let invited: Presence = try capturedAnswer("invited")
        let invitation = try #require(invited.invitations.first)
        #expect(invitation.host == "Grace" && invitation.table?.name == "Friendly Golf")
        #expect(invited.openTables == 1)
    }

    /// Fog of War's queue is counted with the other limited-time modes.
    @Test func theQueueIsFollowedToItsMatch() throws {
        let joined: QueueAnswer = try capturedAnswer("joined")
        #expect(joined.status == .waiting(.fogOfWar, notice: nil))
        #expect(joined.counts?[.fogOfWar] == 1 && joined.counts?[.ranked] == 0)

        let waiting: Presence = try capturedAnswer("waiting")
        #expect(waiting.queue == .waiting(.fogOfWar, notice: nil) && waiting.isPressing)
        #expect(waiting.counts[.fogOfWar] == 1)

        let offered: Presence = try capturedAnswer("offered")
        guard case .offer(let offer) = offered.queue else { throw ReferenceError.notFound("offer") }
        #expect(offer.opponent == "Grace" && offer.mode == .fogOfWar && !offer.accepted)
        #expect(offered.isPressing)

        let matched: Presence = try capturedAnswer("matched")
        guard case .matched = matched.queue else { throw ReferenceError.notFound("match") }
    }

    /// The server ships ahead of the app (DESIGN §6.1).
    @Test func whatThisBuildDoesNotKnowIsLeftOutAlone() throws {
        let presence: Presence = try capturedAnswer("invited") { answer in
            answer["queue"] = ["status": "paused"]
            answer["players"] = [
                ["id": "new-kind"],
                ["id": "g", "display_name": "Grace", "avatar": "club", "solo": false],
            ]
        }
        #expect(presence.queue == .unknown("paused") && !presence.queue.isActive)
        #expect(presence.players.map(\.name) == ["Grace"])
        #expect(presence.invitations.count == 1)
        let catalog: AvatarCatalog = try capturedAnswer("avatars") { answer in
            let known = answer["avatars"] as? [Any] ?? []
            answer["avatars"] = known + [["id": "half"]]
        }
        #expect(!catalog.avatars.isEmpty && !catalog.avatars.contains { $0.id == "half" })
    }

    /// The web asks more often for these too (app.js:5803).
    @Test(arguments: ["tournament", "challenges"])
    func aTournamentOrAChallengeIsPressing(key: String) throws {
        let presence: Presence = try capturedAnswer("idle") { answer in
            answer["tournament"] =
                key == "tournament"
                ? ["id": "cup", "name": "Cup", "status": "live", "room_id": "table"] : NSNull()
            guard key == "challenges" else { return }
            answer["challenges"] = [
                "incoming": [], "notice": NSNull(),
                "outgoing": [
                    "id": "one", "mode": "quick", "from": "Ada", "to": "Grace", "avatar": "club",
                    "expires_at": 1_798_164_592.8,
                ],
            ]
        }
        #expect(presence.isPressing)
    }

    @Test func theCapturedAnswersHoldNoSecrets() throws {
        #expect(SecretScanner.scan(try capturedAnswers()) == .init())
    }
}
