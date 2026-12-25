// SpikeMeasureMarker.h — the Task 4 measurement's earliest in-app timestamp.
//
// A C constructor runs before Swift's `main`, after dyld has loaded the
// binary and its frameworks; the epoch it records is the earliest moment the
// app's own code can mark, so the measurement can tell "app code → first
// frame" apart from the dyld load that precedes it (the dyld-inclusive
// launch→first-frame number comes from the harness's wall clock around
// `simctl launch`, not from here).

#ifndef SpikeMeasureMarker_h
#define SpikeMeasureMarker_h

/// The Unix epoch (seconds, fractional) recorded by the constructor that ran
/// before `main`; 0 if no constructor has run yet.
double spike_measure_app_start_epoch(void);

#endif /* SpikeMeasureMarker_h */