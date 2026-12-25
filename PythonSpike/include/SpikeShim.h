// SpikeShim.h — the M0 CPython spike's whole C surface (DESIGN §6.7; the
// spike plan's Task 2). JSON in, JSON string out: one entry point per engine
// call, over the official PEP 730 Python iOS XCFramework — no PythonKit
// (decision D11's empty dependency list).
//
// The calls are offline_table.py's own, "as offline_table.py defines them"
// (§6.7): each takes its JSON argument and returns the engine's JSON string —
// a table snapshot, or the engine's own refusal {"error": …, "status": …}.
// A Python exception or malformed argument never crashes: it comes back as
// that error shape (§6.7's failure policy — the web's table-error words).
// The engine's argument-free calls (state, bot_move) ignore their argument,
// as offline_table.py defines them.
//
// Memory ownership: every `const char *` returned below is heap-allocated by
// the shim (strdup) and stays valid until the caller passes it to
// spike_free_string(). The caller owns it; the shim never frees it itself and
// never returns a pointer into interpreter memory. spike_free_string(NULL) is
// a no-op. A call returns NULL only under true memory exhaustion — every
// other failure, Python's included, answers with the engine's error JSON;
// callers must handle NULL (SpikeEngine does).
//
// Threading: spike_init() is idempotent and safe from any thread; every call
// takes the GIL for its duration (PyGILState_Ensure), so all of them are safe
// from any thread — the spike pins them to one dedicated thread anyway (§6.7:
// CPython lives off the main thread; the GIL belongs to the interpreter). The
// initializing thread releases the GIL as its last act (PyEval_SaveThread: an
// idle GIL holder never yields it), so engines on different threads — the
// app's and a test's, say — share the one interpreter cleanly. The
// interpreter initializes once per process and is never finalized (the spike's
// engine lives as long as the app does).

#ifndef SpikeShim_h
#define SpikeShim_h

#ifdef __cplusplus
extern "C" {
#endif

/// Initialize the embedded interpreter: Py_Initialize over the PEP 730 iOS
/// configuration (UTF-8 mode, unbuffered stdio, no bytecode written, signal
/// handlers, system logger; home = <app bundle>/python — where the app's
/// BuildPythonStdlib phase installed the standard library), then extract the
/// engine bundle (engine-bundle.json in the app bundle) onto sys.path so
/// `import offline_table` succeeds with nothing missing. Idempotent: later
/// calls are no-ops. Returns 0 on success, 1 on failure — the reason goes to
/// the system log, and engine calls afterwards answer with the error JSON.
int spike_init(void);

/// Deal a new Solo game — offline_table.start: {"username", "avatar", "deck"}
/// JSON in, the table's snapshot JSON out.
const char *spike_start(const char *json_args);

/// Make the player's move — offline_table.act: {"action", "version", …} JSON
/// in, the table after the move out; a refused move comes back as the
/// engine's {"error", "status"}.
const char *spike_act(const char *json_args);

/// Let Golfbot move — offline_table.bot_move. The engine's call takes no
/// argument (it moves if, and only if, it is its to make); json_args is
/// accepted for surface symmetry and ignored, as the engine defines it.
const char *spike_bot_move(const char *json_args);

/// The current snapshot — offline_table.state, which takes no argument
/// (json_args accepted for surface symmetry, ignored, as above); 404's the
/// engine's error shape when no table is being played.
const char *spike_state(const char *json_args);

/// Free a string returned by one of the calls above. Safe with NULL.
void spike_free_string(const char *string);

#ifdef __cplusplus
}
#endif

#endif /* SpikeShim_h */