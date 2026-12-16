# Debugging Parallel Calibration Issues

## The Problem You Were Experiencing

Error: `task 14 failed - "cannot open the connection" in calibrar::calibrate()`

### Root Cause
When running calibration in parallel, multiple worker processes execute Atlantis model runs concurrently and then immediately try to read the output files. This creates race conditions where:

1. Files are still being flushed to disk
2. File systems have locking issues preventing simultaneous reads
3. Network delays (if on shared storage)
4. Output files from task 14 may not be fully written before reading begins

## The Fix Applied

I've added **automatic retry logic with exponential backoff** to all critical file-reading operations:

### Files Modified:
1. **Created `R/read_file_with_retry.R`** - Utility function that wraps file reads with retry logic
2. **Updated `R/return_real_tstop.R`** - Now retries when checking simulation completion
3. **Updated `R/open_main_nc.R`** - Now retries when opening main output NetCDF files
4. **Updated `R/open_catch_nc.R`** - Now retries when opening catch output NetCDF files
5. **Updated `R/extract_biomass_main.R`** - Now retries when reading text output files

### How the Retry Logic Works:
- **Max retries**: 5 attempts
- **Initial delay**: 100ms (0.1 seconds)
- **Backoff pattern**: 100ms → 200ms → 400ms → 800ms → 1600ms
- **Total max wait**: ~3.1 seconds per file read

## If You Still Get Errors

If you continue to see "cannot open the connection" errors after this fix, try these debugging steps:

### 1. Enable Verbose Output (Temporary Debugging)
Add this to your calibration setup to see which files are being accessed:

```r
# In your calibration script, add:
calibration$control$debug <- TRUE
```

### 2. Check Storage System Performance
Run this diagnostic:
```bash
# Check if output folder is on a slow/networked filesystem
df -h RUN/i0/outputFolder/

# Monitor disk I/O during a run (in another terminal)
iostat -x 1
```

### 3. Increase Retry Parameters (Advanced)
If you want more aggressive retries, edit `read_file_with_retry()` in `R/read_file_with_retry.R`:
```r
# Change these lines:
max_retries <- 5           # Increase to 10 for more retries
initial_delay <- 0.1       # Keep at 0.1 or decrease to 0.05
```

### 4. Reduce Parallel Workers
Try running with fewer workers to reduce file contention:
```r
control <- list(
  nCores = 4,    # Reduce from your current setting
  # ... other settings
)
```

### 5. Check for Disk Space Issues
If the disk is full or nearly full, file operations can fail:
```bash
df -h RUN/
```

## Monitoring Your Runs

To see which task is failing in parallel execution:

```r
# After getting an error, check the logs
tail -f RUN/*/log.txt

# Or check which runs completed successfully
for i in {0..16}; do
  echo "Run $i:"
  tail -1 RUN/i$i/outputFolder/outputSETASBiomIndx.txt 2>/dev/null | head -c 50
done
```

## Common Error Messages and Fixes

| Error | Likely Cause | Fix |
|-------|-------------|-----|
| "cannot open the connection" | File still writing/locking | Already fixed with retry logic |
| "Cannot read netCDF file" | NetCDF file corrupted | Re-run that iteration |
| "subscript out of bounds" | Output file too short | Check if Atlantis crashed (use `is.stopped()`) |
| "No nitrogen variable found" | Group turned off | Check functional groups configuration |

## Testing the Fix

After these changes, run a small test calibration:

```r
# Small test with just 2 cores
control <- list(
  nCores = 2,
  nIteration = 10,
  restart.file = "test_restart"
)

# Run and monitor
result <- run_calibration(calibration)
```

If this works without errors, gradually increase `nCores` to find the optimal setting for your hardware.

## Technical Details

The issue is fundamentally about **file I/O synchronization** in parallel environments:

```
Sequential (Working):              Parallel (Problematic):
Atlantis run 1 → Read output 1   Atlantis run 1 ↓    ↓ Read output 1 (too early!)
Atlantis run 2 → Read output 2   Atlantis run 2 → Read output 2 (file locking)
                                 Atlantis run 3 → Read output 3
```

The retry logic gives the filesystem time to synchronize:

```
Parallel (Fixed with Retries):
Atlantis run 1 ↓    ↓ Read output 1 (retry if needed)
Atlantis run 2 → Read output 2 (file available after retry)
Atlantis run 3 → Read output 3
```

## Questions?

If problems persist:
1. Note the exact error message and which task number failed
2. Check the content of `RUN/i<task_number>/log.txt`
3. Run with `nCores = 1` to test if it's truly a parallel issue
4. Check `RUN/i<task_number>/outputFolder/outputSETASBiomIndx.txt` to verify the run completed
