// SpikeMeasureMarker.c — the Task 4 measurement's earliest in-app timestamp.
// See SpikeMeasureMarker.h: a constructor runs before `main`, after dyld has
// loaded the binary and its frameworks (including Python.framework, which the
// app binary links directly), so this is the earliest the app's own code can
// mark. The dyld load itself precedes this and is measured by the harness's
// wall clock around `simctl launch`.

#include "SpikeMeasureMarker.h"

#include <sys/time.h>

static double app_start_epoch = 0.0;

__attribute__((constructor)) static void record_app_start(void) {
    struct timeval now;
    gettimeofday(&now, NULL);
    app_start_epoch = (double) now.tv_sec + (double) now.tv_usec / 1000000.0;
}

double spike_measure_app_start_epoch(void) {
    return app_start_epoch;
}