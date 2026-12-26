"""Capture real table snapshots from GolfBot's own server, for the decoding tests.

    python tools/ios/capture_snapshots.py <GolfBot checkout> <golf-ios checkout>

Plays short games at every kind of table through the server's HTTP API, in this process,
with moves chosen at random from what the server says is legal. Keeps one snapshot for each
distinct situation (status, phase, what is legal, whose turn, which marks are on the cards)
and writes them to Fixtures/snapshots/<table>.json. The answers that are not tables (the
session, the avatars, presence) go to Fixtures/answers.json.

One-way: reads the GolfBot checkout, writes only those. Every player is an
invented guest and nothing reaches a real server or database.

The deals are seeded, but ids and times are not, so two runs differ in detail. The test is
that every snapshot still decodes, not that the files stay the same.
"""
import json
import os
import random
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from unittest.mock import patch

MAX_MOVES = 160


def signature(state):
    game = state["game"]
    if game is None:
        return (state["status"], None, bool(state["void_offer"]), len(state["names"]))
    slots = [slot for hand in game["players"] for slot in hand]
    legal = game["legal"]
    draft = state["draft"]
    return (
        state["status"], game["phase"], game["decision_player"] == state["viewer"],
        tuple(sorted(key for key, value in legal.items() if value and value != [[], []])),
        (game["ability"] or {}).get("kind"),
        tuple(mark for mark in ("burned", "locked", "peeked", "fog") if any(slot.get(mark) for slot in slots)),
        bool(game["held"]), game.get("held_hidden"), game["discard_locked"], bool(game["last_guess"]),
        bool(state["void_offer"]), bool(state["forced"]), draft and (draft["done"], draft["step"]),
    )


class Recorder:
    def __init__(self):
        self.kept, self.seen = [], set()

    def add(self, state, note=""):
        key = (note, state["spectator"], *signature(state))
        if key not in self.seen:
            self.seen.add(key)
            self.kept.append(state)
        return state


def choose(state, rng):
    """One legal move for this viewer, or None when it is not theirs to make."""
    game, draft = state["game"], state["draft"]
    if state["status"] != "playing" or game is None:
        return None
    if draft and not draft["done"]:
        if not draft["pair"]:
            return None
        # (half of Royal pairs on its own is sent in a way of its own: take it when it comes)
        return {"action": "draft_pick", "rule": next(
            (rule for rule in draft["pair"] if rule == "royal_jacks"), rng.choice(draft["pair"]))}
    legal, moves = game["legal"], []
    if legal["guess"]:
        # (now and then the right rank, so the trade that follows is captured too)
        return {"action": "guess", "rank": rng.randint(1, 13)}
    if legal["pick"]:
        return {"action": "pick", "refs": [rng.choice(legal["pick"])]}
    if legal["trade"][0]:
        return {"action": "swap", "refs": [rng.choice(side) for side in legal["trade"]]}
    if legal["bonus"]:
        marks = {(p, i) for p, hand in enumerate(game["players"]) for i, slot in enumerate(hand)
                 if slot.get("burned") or slot.get("locked")}
        refs = [ref for ref in game["table_refs"] if tuple(ref) not in marks
                and not (ref[0] == "discard" and game["discard_locked"])]
        return {"action": "swap", "refs": rng.sample(refs, 2)}
    if legal["arrange"]:
        return {"action": "arrange", "columns": rng.choice(legal["arrange"])}
    if legal["keep_layout"]:
        return {"action": "arrange"}
    moves += [{"action": "flip", "index": i} for i in legal["flip"]]
    moves += [{"action": "swap", "index": i} for i in legal["swap"]]
    moves += [{"action": key} for key in ("draw", "discard", "end_turn") if legal[key]]
    return rng.choice(moves) if moves else None


class Table:
    """One table and the clients seated at it."""

    def __init__(self, store, room_id, clients, recorder, rng, staged=None):
        self.store, self.id, self.clients = store, room_id, clients
        self.staged = staged or {}
        self.recorder, self.rng = recorder, rng

    def state(self, client, note=""):
        answer = client.get(f"/api/lobbies/{self.id}/state")
        answer.raise_for_status()
        return self.recorder.add(answer.json(), note)

    def act(self, client, move):
        version = self.store.rooms[self.id].version
        answer = client.post(f"/api/lobbies/{self.id}/action", json={**move, "version": version})
        if answer.status_code != 200:
            raise RuntimeError(f"{move} refused: {answer.status_code} {answer.text}")
        return self.recorder.add(answer.json())

    def play(self, moves=MAX_MOVES):
        """Play on until the game ends, looking at the table from every seat after each move."""
        for _ in range(moves):
            states = [(client, self.state(client)) for client in self.clients]
            turn = [(client, move) for client, state in states if (move := self.pick(state))]
            if not turn:
                return states[0][1]["status"]
            self.act(*self.rng.choice(turn))
        return "playing"

    def pick(self, state):
        move = choose(state, self.rng)
        if move and self.staged and state["viewer"] == 0:
            # (the cards dealt to be shown are turned up, and kept)
            shown = [index for index in state["game"]["legal"]["flip"] if index in self.staged]
            if shown:
                return {"action": "flip", "index": shown[0]}
            if state["game"]["legal"]["end_turn"]:
                return {"action": "end_turn"}
        if move and move["action"] == "guess" and self.rng.random() < 0.5:
            game = self.store.rooms[self.id].game
            move["rank"] = game.players[game.current][game.guess_pending["target"]].card.rank
        return move


def capture(golfbot, out, names=()):
    """Capture these tables, or all of them, one after another."""
    os.environ.update(GOLFBOT_DEBUG="", GOLFBOT_OFFLINE="1")  # (no app of its own, no database)
    sys.path.insert(0, str(golfbot))
    from fastapi.testclient import TestClient

    import limited_modes
    import rule_draft
    from bot_workers import BotWorkers
    from game import RULE_OPTIONS
    from server import Store, create_app

    out.mkdir(parents=True, exist_ok=True)
    opened = {"open": True, "opens_in": 0, "closes_in": 3600, "days": 7, "released": True}
    every = {key: True for key, _ in RULE_OPTIONS}

    def write(name, recorder):
        text = json.dumps({"snapshots": recorder.kept}, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
        # (one snapshot to a line: a new capture's diff can be read)
        text = text.replace(',{"ai_match"', ',\n{"ai_match"').replace('[{"ai_match"', '[\n{"ai_match"', 1)
        (out / f"{name}.json").write_text(text + "\n", encoding="utf-8", newline="\n")
        phases = sorted({state["game"]["phase"] for state in recorder.kept if state["game"]})
        print(f"{name:12} {len(recorder.kept):4} snapshots  {len(text) // 1024:5} KB  {', '.join(phases)}")

    def session():
        """A fresh server, and a way to sit new guests down at it."""
        store = Store()
        app = create_app(store)

        def player():
            client = TestClient(app)
            client.get("/api/session").raise_for_status()
            return client
        return store, player

    def post(client, path, **body):
        answer = client.post(path, json=body)
        answer.raise_for_status()
        return answer.json()

    def stage(store, room_id, ranks):
        """Give seat 0 these ranks, by index, each traded for the card in its place."""
        game = store.rooms[room_id].game
        hand, others = game.players[0], [slot for layout in game.players[1:] for slot in layout]
        for index, rank in ranks.items():
            pile = next((i for i, card in enumerate(game.draw_pile) if card.rank == rank), None)
            if pile is not None:
                hand[index].card, game.draw_pile[pile] = game.draw_pile[pile], hand[index].card
                continue
            spare = [slot for i, slot in enumerate(hand) if i not in ranks or i > index]
            held = next((slot for slot in [hand[index], *spare, *others] if slot.card.rank == rank), None)
            if held is None:  # (it is the discard)
                hand[index].card, game.discard_pile[-1] = game.discard_pile[-1], hand[index].card
            else:
                hand[index].card, held.card = held.card, hand[index].card

    def hosted(name, games, seats=2, rules=None, staged=None, **settings):
        """Games at a table one guest hosts and the others join."""
        recorder = Recorder()
        for seed in range(games):
            random.seed(seed)
            store, player = session()
            clients = [player() for _ in range(seats)]
            body = {"username": "Ada", "best_of": 3, "house_rules": rules is None, "rules": rules or {}, **settings}
            state = recorder.add(post(clients[0], "/api/lobbies", **body))
            for seat, client in enumerate(clients[1:]):
                recorder.add(post(client, f"/api/lobbies/{state['id']}/join", username=("Grace", "Alan", "Edsger")[seat]))
            table = Table(store, state["id"], clients, recorder, random.Random(seed), staged)
            if settings.get("game_type") == "many":
                table.act(clients[0], {"action": "start"})
            if staged:
                stage(store, table.id, staged)
            if seed == 0:
                watcher = player()
                recorder.add(post(watcher, f"/api/spectate/{table.id}"), "watch")
                post(clients[0], f"/api/lobbies/{table.id}/emote", emote="laughing")
                table.state(clients[1], "emote")
            for _ in range(2 if seed == 0 else 1):
                if table.play() == "round_over":
                    for client in clients:
                        table.act(client, {"action": "next_round"})
            if seed == 0:
                post(clients[1], f"/api/lobbies/{table.id}/leave")
                table.state(clients[0], "left")
        write(name, recorder)

    def queued(name, mode, games, staged=None):
        """Games at a table two guests are matched at from one of the casual queues."""
        recorder = Recorder()
        for seed in range(games):
            random.seed(seed)
            store, player = session()
            clients = [player(), player()]
            post(clients[0], "/api/queue/join", username="Ada", mode=mode)
            offer = post(clients[1], "/api/queue/join", username="Grace", mode=mode)
            for client in clients:
                matched = post(client, f"/api/queue/offers/{offer['id']}/respond", accept=True)
            table = Table(store, matched["room_id"], clients, recorder, random.Random(seed),
                          staged if seed else None)
            for client in clients:
                answer = client.post("/api/queue/enter")
                answer.raise_for_status()
                recorder.add(answer.json())
            if staged and seed:
                stage(store, table.id, staged)
            if mode == "ranked":
                post(clients[0], f"/api/lobbies/{table.id}/void-offer")
                table.state(clients[1], "void")
                post(clients[1], f"/api/lobbies/{table.id}/void-reply", accept=False)
            table.play()
        write(name, recorder)

    def solo(name, start, moves):
        """A table with no other guest: Golfbot's moves come on their own a moment later, and
        in Practice only while the table's socket is open."""
        recorder = Recorder()
        random.seed(0)
        store = Store()
        with TestClient(create_app(store)) as client:
            client.get("/api/session").raise_for_status()
            state = recorder.add(start(client))
            table, rng = Table(store, state["id"], [client], recorder, random.Random(0)), random.Random(0)
            until = time.monotonic() + 30
            with client.websocket_connect(f"/ws/{table.id}") as socket:
                recorder.add(socket.receive_json(), "socket")
                while moves and time.monotonic() < until:
                    state = table.state(client)
                    move = choose(state, rng)
                    if move:
                        table.act(client, move)
                        moves -= 1
                    elif state["status"] != "playing":
                        break
                    else:
                        time.sleep(0.1)
        write(name, recorder)

    def answers(name):
        """What the server says of a player and those around them, in each place they can stand."""
        random.seed(0)
        store, player = session()
        ada, grace = player(), player()

        def presence(client, username):
            return post(client, "/api/presence", username=username, avatar="club", visible=True)
        kept = {"avatars": ada.get("/api/avatars").json()}
        kept["session"] = {key: value for key, value in ada.get("/api/session").json().items()
                           if key not in ("csrf_token", "google_nonce", "google_client_id", "player_id")}
        presence(grace, "Grace")
        kept["idle"] = presence(ada, "Ada")
        table = post(grace, "/api/lobbies", username="Grace")
        guest = presence(grace, "Grace")["players"][0]
        post(grace, f"/api/lobbies/{table['id']}/invite", player_id=guest["id"])
        kept["invited"] = presence(ada, "Ada")
        post(grace, f"/api/lobbies/{table['id']}/leave")
        kept["joined"] = post(ada, "/api/queue/join", username="Ada", mode="fog")
        kept["waiting"] = presence(ada, "Ada")
        offer = post(grace, "/api/queue/join", username="Grace", mode="fog")
        kept["offered"] = presence(ada, "Ada")
        post(grace, f"/api/queue/offers/{offer['id']}/respond", accept=True)
        post(ada, f"/api/queue/offers/{offer['id']}/respond", accept=True)
        kept["matched"] = presence(ada, "Ada")
        text = json.dumps(kept, ensure_ascii=False, indent=1, sort_keys=True)
        (out.parent / "answers.json").write_text(text + "\n", encoding="utf-8", newline="\n")
        print(f"{name:12} {', '.join(kept)}")

    jobs = {
        "answers": answers,
        "house": lambda name: hosted(name, 4),
        "every-rule": lambda name: hosted(name, 16, rules=every),
        "four-kind": lambda name: hosted(name, 4, rules={"four_kind": True}, staged={0: 7, 1: 7, 2: 7, 3: 7}),
        "locks": lambda name: hosted(name, 3, rules={"interlocking_tens": True}, staged={0: 10, 3: 10}),
        "many": lambda name: hosted(name, 3, seats=4, game_type="many", rules=every),
        "ranked": lambda name: queued(name, "ranked", 1),
        "quick": lambda name: queued(name, "quick", 1),
        "rule-draft": lambda name: queued(name, "draft", 8),
        "bonanza": lambda name: queued(name, "bonanza", 4),
        "fog": lambda name: queued(name, "fog", 8, staged={0: 11, 3: 11}),
        "practice": lambda name: solo(name, lambda c: post(
            c, "/api/solo", username="Ada", house_rules=True, practice=True, best_of=None), 30),
        "pass-play": lambda name: solo(name, lambda c: post(c, "/api/pass-play", names=["Ada", "Grace", "Alan"]), 60),
        "tutorial": lambda name: solo(name, lambda c: post(c, "/api/tutorial", username="Ada"), 12),
        "daily-puzzle": lambda name: solo(name, lambda c: post(c, "/api/puzzle"), 10),
        "rule-puzzle": lambda name: solo(name, lambda c: post(c, "/api/rule-puzzle"), 4),
    }
    async def no_choice(workers, position):
        """Golfbot's search runs in processes of its own; without it, it plays its fallback move."""

    with patch.object(BotWorkers, "choose", no_choice), \
            patch.object(limited_modes.Mode, "window", lambda mode, now, always=False: dict(opened)), \
            patch.object(rule_draft, "window", lambda now, always=False: dict(opened)):
        for name in names or jobs:
            jobs[name](name)


def source(golfbot, out):
    """Note which GolfBot commit the snapshots came from."""
    try:
        commit = subprocess.run(["git", "-C", str(golfbot), "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        commit = os.environ.get("GOLFBOT_COMMIT", "unknown")
    (out / "SOURCE").write_text(commit + "\n", encoding="utf-8", newline="\n")


TABLES = ("answers", "practice", "tutorial", "daily-puzzle", "every-rule", "rule-puzzle", "pass-play", "many", "bonanza",
          "rule-draft", "fog", "house", "four-kind", "locks", "ranked", "quick")

if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    checkout, target = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve() / "Fixtures" / "snapshots"
    # (each table is a server of its own, so four can be captured at once)
    with ProcessPoolExecutor(4) as pool:
        for job in [pool.submit(capture, checkout, target, (name,)) for name in TABLES]:
            job.result()
    source(checkout, target)
