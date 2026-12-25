// SpikeShim.c — the M0 CPython spike's C surface (DESIGN §6.7). See
// SpikeShim.h for the contract: JSON in, JSON string out; Python errors and
// malformed arguments come back as the engine's own error JSON, never a crash;
// returned strings are owned by the caller (spike_free_string).
//
// The initialization sequence mirrors the official testbed the XCFramework
// carries (testbed/TestbedTests.m) and the guide's configuration list
// (docs.python.org/3.14/using/ios.html §7.2.2): isolated config, UTF-8 mode,
// system logger, no buffered stdio, no bytecode written (the bundle is signed;
// D14), signal handlers installed, home at <bundle>/python.

#include "include/SpikeShim.h"

#include <Python.h>

#include <libgen.h>
#include <mach-o/dyld.h> // _NSGetExecutablePath (the iOS SDK declares it here, not in mach-o/getPath.h)
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

// The engine's entry module and the bundle file the app carries (copied in by
// the BuildPythonStdlib phase; DESIGN §6.7, §16.1).
static const char *const k_engine_module = "offline_table";
static const char *const k_bundle_name = "engine-bundle.json";

// The bootstrap the shim runs once, after Py_Initialize: extract the bundle's
// files — the engine's import closure plus RULES.md — into a temp directory
// and put it on sys.path, so `import offline_table` (and rule_help.py's
// RULES.md read, Path(__file__).with_name) succeed with nothing missing.
// tempfile on iOS resolves to the app's own sandbox temp directory;
// write_bytecode is off, so no .pyc is written (D14: the bundle is stamped at
// build time and signed). The bundle's path arrives through the environment —
// os.environ is the process's own, which isolated config does not hide from
// Python code, and it keeps the path out of the C string literal.
static const char *const k_bootstrap =
    "import json, os, sys, tempfile\n"
    "_dest = os.path.join(tempfile.gettempdir(), 'golf-engine')\n"
    "os.makedirs(_dest, exist_ok=True)\n"
    "_bundle = os.environ['GOLF_SPIKE_BUNDLE']\n"
    "with open(_bundle, encoding='utf-8') as _f:\n"
    "    _spec = json.load(_f)\n"
    "for _name, _src in _spec['files'].items():\n"
    "    with open(os.path.join(_dest, _name), 'w', encoding='utf-8') as _f:\n"
    "        _f.write(_src)\n"
    "with open(os.path.join(_dest, 'RULES.md'), 'w', encoding='utf-8') as _f:\n"
    "    _f.write(_spec['rules'])\n"
    "if _dest not in sys.path:\n"
    "    sys.path.insert(0, _dest)\n"
    "import offline_table\n";

// The last-resort answer when even the error string cannot be allocated:
// heap-allocated like every other return, so spike_free_string stays safe on
// whatever a call hands back (a static stand-in would crash free()).
static const char *unanswerable(void) {
    return strdup("{\"error\": \"The engine could not answer right now.\", \"status\": 500}");
}

// Interpreter state, guarded by g_lock: 0 = not initialized, 1 = ready,
// -1 = failed (g_init_error says why). g_table is offline_table's module
// object — a strong reference held for the process's lifetime; the spike
// never finalizes the interpreter (§6.7: the engine lives as long as the app).
static int g_state = 0;
static char g_init_error[256];
static PyObject *g_table = NULL;
static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;

// The app bundle's path, from the executable's own location
// (<bundle>/PythonSpike): _NSGetExecutablePath is the embedding-friendly way
// (no argv, no environment). Returns 1 and fills buf on success.
static int bundle_path(char *buf, size_t buflen) {
    char executable[PATH_MAX];
    uint32_t size = sizeof(executable);
    if (_NSGetExecutablePath(executable, &size) != 0) {
        return 0;
    }
    // dirname() may modify its argument, and its result is valid only until
    // the next call: dirname a private copy.
    char copy[PATH_MAX];
    if (strlen(executable) >= sizeof(copy)) {
        return 0;
    }
    strcpy(copy, executable);
    char *bundle = dirname(copy);
    if (bundle == NULL || strlen(bundle) >= buflen) {
        return 0;
    }
    strcpy(buf, bundle);
    return 1;
}

// The set exception's text, for the log and the error JSON; clears the error
// indicator. The caller frees the result.
static char *take_exception_text(void) {
    PyObject *type = NULL;
    PyObject *value = NULL;
    PyObject *traceback = NULL;
    PyErr_Fetch(&type, &value, &traceback);
    PyObject *text = value != NULL ? PyObject_Str(value) : NULL;
    const char *utf8 = text != NULL ? PyUnicode_AsUTF8(text) : NULL;
    char *result = utf8 != NULL ? strdup(utf8) : NULL;
    if (result == NULL) {
        result = strdup("the engine raised an exception");
    }
    Py_XDECREF(text);
    Py_XDECREF(type);
    Py_XDECREF(value);
    Py_XDECREF(traceback);
    return result;
}

// JSON-escape src into a freshly allocated string: the engine's error words
// can carry quotes, backslashes and newlines, and the error shape must stay
// valid JSON whatever the exception said (§6.7's failure policy).
static char *json_escape(const char *src) {
    size_t length = strlen(src);
    char *out = malloc(length * 6 + 1); // worst case: every char \uXXXX
    if (out == NULL) {
        return NULL;
    }
    char *cursor = out;
    for (const char *p = src; *p != '\0'; p++) {
        unsigned char c = (unsigned char)*p;
        switch (c) {
            case '"': *cursor++ = '\\'; *cursor++ = '"'; break;
            case '\\': *cursor++ = '\\'; *cursor++ = '\\'; break;
            case '\n': *cursor++ = '\\'; *cursor++ = 'n'; break;
            case '\r': *cursor++ = '\\'; *cursor++ = 'r'; break;
            case '\t': *cursor++ = '\\'; *cursor++ = 't'; break;
            default:
                if (c < 0x20) {
                    static const char hex[] = "0123456789abcdef";
                    *cursor++ = '\\';
                    *cursor++ = 'u';
                    *cursor++ = '0';
                    *cursor++ = '0';
                    *cursor++ = hex[c >> 4];
                    *cursor++ = hex[c & 0xF];
                } else {
                    *cursor++ = *p;
                }
        }
    }
    *cursor = '\0';
    return out;
}

// The engine's error shape ({"error": …, "status": …}, as offline_table.py's
// _error answers): heap-allocated, caller-owned; NULL only under true memory
// exhaustion, which the caller's NULL handling covers.
static const char *error_json(const char *message, int status) {
    char *escaped = message != NULL ? json_escape(message) : NULL;
    const char *text = escaped != NULL ? escaped : "the engine raised an exception";
    int needed = snprintf(NULL, 0, "{\"error\": \"%s\", \"status\": %d}", text, status);
    char *out = needed > 0 ? malloc((size_t)needed + 1) : NULL;
    if (out == NULL) {
        free(escaped);
        return NULL;
    }
    snprintf(out, (size_t)needed + 1, "{\"error\": \"%s\", \"status\": %d}", text, status);
    free(escaped);
    return out;
}

// The real init, called with g_lock held. Returns 0 on success; on failure
// g_init_error says why (it surfaces through the engine calls' error JSON).
static int initialize(void) {
    char bundle[PATH_MAX];
    if (!bundle_path(bundle, sizeof(bundle))) {
        snprintf(g_init_error, sizeof(g_init_error), "could not locate the app bundle");
        return 1;
    }
    char bundle_file[PATH_MAX + 32];
    snprintf(bundle_file, sizeof(bundle_file), "%s/%s", bundle, k_bundle_name);
    if (access(bundle_file, R_OK) != 0) {
        snprintf(g_init_error, sizeof(g_init_error),
                 "%s is missing from the app bundle (the BuildPythonStdlib phase copies it)",
                 bundle_file);
        return 1;
    }
    setenv("GOLF_SPIKE_BUNDLE", bundle_file, 1);

    PyPreConfig preconfig;
    PyConfig config;
    PyPreConfig_InitIsolatedConfig(&preconfig);
    PyConfig_InitIsolatedConfig(&config);

    // The guide's configuration (§7.2.2).
    preconfig.utf8_mode = 1;
    config.use_system_logger = 1;
    config.buffered_stdio = 0;
    config.write_bytecode = 0;
    config.install_signal_handlers = 1;

    PyStatus status = Py_PreInitialize(&preconfig);
    if (PyStatus_Exception(status)) {
        snprintf(g_init_error, sizeof(g_init_error), "Py_PreInitialize: %s",
                 status.err_msg != NULL ? status.err_msg : "unknown error");
        PyConfig_Clear(&config);
        return 1;
    }

    // home = <bundle>/python — where BuildPythonStdlib installed the
    // standard library (python/lib/python3.15).
    char python_home[PATH_MAX + 16];
    snprintf(python_home, sizeof(python_home), "%s/python", bundle);
    wchar_t *home = Py_DecodeLocale(python_home, NULL);
    if (home == NULL) {
        snprintf(g_init_error, sizeof(g_init_error), "could not encode the interpreter home");
        PyConfig_Clear(&config);
        return 1;
    }
    status = PyConfig_SetString(&config, &config.home, home);
    PyMem_RawFree(home);
    if (PyStatus_Exception(status)) {
        snprintf(g_init_error, sizeof(g_init_error), "could not set the interpreter home: %s",
                 status.err_msg != NULL ? status.err_msg : "unknown error");
        PyConfig_Clear(&config);
        return 1;
    }

    status = PyConfig_Read(&config);
    if (PyStatus_Exception(status)) {
        snprintf(g_init_error, sizeof(g_init_error), "PyConfig_Read: %s",
                 status.err_msg != NULL ? status.err_msg : "unknown error");
        PyConfig_Clear(&config);
        return 1;
    }

    // argv[0] identifies the process; isolated config reads nothing else.
    char *argv[1] = {(char *)"PythonSpike"};
    status = PyConfig_SetBytesArgv(&config, 1, argv);
    if (PyStatus_Exception(status)) {
        snprintf(g_init_error, sizeof(g_init_error), "PyConfig_SetBytesArgv: %s",
                 status.err_msg != NULL ? status.err_msg : "unknown error");
        PyConfig_Clear(&config);
        return 1;
    }

    status = Py_InitializeFromConfig(&config);
    if (PyStatus_Exception(status)) {
        snprintf(g_init_error, sizeof(g_init_error), "Py_InitializeFromConfig: %s",
                 status.err_msg != NULL ? status.err_msg : "unknown error");
        PyConfig_Clear(&config);
        return 1;
    }

    // Extract the bundle onto sys.path and import the engine. A bootstrap
    // failure is an init failure: the engine cannot run without its files.
    if (PyRun_SimpleString(k_bootstrap) != 0) {
        char *text = take_exception_text();
        snprintf(g_init_error, sizeof(g_init_error), "engine bootstrap: %s", text);
        free(text);
        return 1;
    }

    g_table = PyImport_ImportModule(k_engine_module);
    if (g_table == NULL) {
        char *text = take_exception_text();
        snprintf(g_init_error, sizeof(g_init_error), "import %s: %s", k_engine_module, text);
        free(text);
        return 1;
    }

    // The initializing thread holds the GIL after Py_InitializeFromConfig —
    // and an idle GIL holder never yields it (the eval-loop breaker only
    // runs while Python code executes), so every other worker thread would
    // wait on it forever. Release it here: the saved thread state is kept
    // for the interpreter's lifetime (the spike never finalizes), and every
    // worker — this one included — takes the GIL through PyGILState_Ensure
    // per call (SpikeShim.h's threading contract).
    PyEval_SaveThread();
    return 0;
}

int spike_init(void) {
    pthread_mutex_lock(&g_lock);
    if (g_state != 0) {
        int state = g_state;
        pthread_mutex_unlock(&g_lock);
        return state == 1 ? 0 : 1;
    }
    int result = initialize();
    g_state = result == 0 ? 1 : -1;
    pthread_mutex_unlock(&g_lock);
    return result;
}

// One engine call: `name` is offline_table's function, `json_args` its
// argument (NULL for the calls the engine defines as argument-free). Returns
// a heap-allocated JSON string the caller frees with spike_free_string —
// never NULL, never a crash: a Python error becomes the engine's error JSON.
static const char *run_call(const char *name, const char *json_args, int takes_args) {
    if (spike_init() != 0) {
        // The init reason is a shared static buffer: shape the error inside
        // the lock, so no later init can overwrite it mid-escape.
        pthread_mutex_lock(&g_lock);
        const char *result = error_json(
            g_init_error[0] != '\0' ? g_init_error : "the interpreter did not initialize", 500);
        pthread_mutex_unlock(&g_lock);
        return result;
    }

    PyGILState_STATE gil = PyGILState_Ensure();
    const char *result = NULL;
    PyObject *function = PyObject_GetAttrString(g_table, name);
    if (function == NULL) {
        char *text = take_exception_text();
        result = error_json(text, 500);
        free(text);
    } else {
        PyObject *returned = takes_args ? PyObject_CallFunction(function, "s", json_args != NULL ? json_args : "")
                                        : PyObject_CallNoArgs(function);
        Py_DECREF(function);
        if (returned == NULL) {
            char *text = take_exception_text();
            result = error_json(text, 500);
            free(text);
        } else if (PyUnicode_Check(returned)) {
            const char *utf8 = PyUnicode_AsUTF8(returned);
            result = utf8 != NULL ? strdup(utf8) : NULL;
            Py_DECREF(returned);
        } else {
            result = error_json("the engine answered something that is not JSON", 500);
            Py_DECREF(returned);
        }
    }
    PyGILState_Release(gil);
    return result != NULL ? result : unanswerable();
}

const char *spike_start(const char *json_args) {
    return run_call("start", json_args, 1);
}

const char *spike_act(const char *json_args) {
    return run_call("act", json_args, 1);
}

const char *spike_bot_move(const char *json_args) {
    (void)json_args; // the engine's call takes no argument (see SpikeShim.h)
    return run_call("bot_move", NULL, 0);
}

const char *spike_state(const char *json_args) {
    (void)json_args; // the engine's call takes no argument (see SpikeShim.h)
    return run_call("state", NULL, 0);
}

void spike_free_string(const char *string) {
    free((void *)string);
}