import time
import lldb

start_time = None

def start_timer(frame, bp_loc, internal_dict):
    global start_time
    start_time = time.perf_counter()
    return False  # False tells LLDB not to stop at the breakpoint

def stop_timer(frame, bp_loc, internal_dict):
    global start_time
    if start_time is not None:
        elapsed = (time.perf_counter() - start_time) * 1000
        print(f"[LLDB Timer] Elapsed: {elapsed:.3f} ms")
        start_time = None
    return False
