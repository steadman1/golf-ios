// PythonSpike-Bridging-Header.h — the spike app's Swift↔C seam. The shim is
// C against libPython (decision D11's empty dependency list — no PythonKit);
// Swift sees only SpikeShim.h's five calls, never Python's own types.
//
// The header deliberately imports nothing else: Python.h stays on the C side
// of the seam (SpikeShim.c), where the interpreter's headers belong.

#include "include/SpikeShim.h"
// The Task 4 measurement's earliest in-app timestamp (a C constructor before
// `main`); see SpikeMeasureMarker.h. Not Python's own header — Python.h stays
// on the C side of the seam (SpikeShim.c).
#include "SpikeMeasureMarker.h"