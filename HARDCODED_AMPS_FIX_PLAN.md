# Fix Plan: Replace Hardcoded AMPS References with Dynamic Pattern Matching

## Problem
The code contains hardcoded default values for AMPS model (Puget Sound) which causes failures when using different models like SETAS. The error "Failed to read biomass output AMPS_OUTBiomIndx.txt" occurs because the system expects AMPS format filenames but SETAS produces "outputSETASBiomIndx.txt".

## Root Cause Analysis

### Hardcoded Defaults Found:
1. **`R/read_atlantis.R` (Line 41)** — Default parameter values:
   - `txt.filename = "outputFolder/AMPS_OUTBiomIndx.txt"` ❌ HARDCODED
   - `run.filename = "PugetSound_run.prm"` ❌ HARDCODED

2. **Call Chain Issue in `R/run_model.R` (Line 187-189)**:
   - Calls `read_atlantis()` but does NOT pass `txt.filename`
   - Falls back to hardcoded AMPS default
   - Passes `run.filename = run.prm` ✅ (this works because it's parameterized)

### Why It Fails:
- SETAS model outputs: `outputSETASBiomIndx.txt` (matches prefix)
- Code looks for: `AMPS_OUTBiomIndx.txt` (hardcoded)
- File not found → "cannot open the connection" error

---

## Solution Overview

### Strategy: Dynamic Filename Generation
Instead of hardcoding filenames, generate them dynamically based on the `prefix` parameter that's already passed through the call chain.

### Filename Patterns:
- **AMPS format**: `AMPS_OUTBiomIndx.txt` (prefix with `_OUT` infix)
- **SETAS format**: `outputSETASBiomIndx.txt` (prefix directly concatenated)
- **Generic pattern**: Extract from prefix, detect which format applies

### Key Insight:
The `prefix` parameter is already available throughout the call chain:
- `run_model()` receives it ✅
- `read_atlantis()` receives it ✅
- We just need to use it to generate filenames

---

## Implementation Plan

### Step 1: Create Helper Functions
**File:** `R/get_output_filename.R` (NEW)

Create functions to generate filenames dynamically using generic pattern matching:

**Function 1: Generate Biomass Output Filename**
```R
get_biomass_txt_filename <- function(prefix, output.dir = "outputFolder") {
  # Generic pattern: prefix + "BiomIndx.txt"
  # Works for any model that follows the convention of naming outputs with their prefix
  # Example: prefix "outputFolder/outputSETAS" → "outputFolder/outputSETASBiomIndx.txt"
  # Example: prefix "outputFolder/AMPS" → "outputFolder/AMPSBiomIndx.txt"
  
  prefix_name <- basename(prefix)
  return(file.path(output.dir, paste0(prefix_name, "BiomIndx.txt")))
}
```

**Function 2: Find Run Parameter File**
```R
get_run_filename <- function(master_dir = ".") {
  # Generic pattern: Search for file containing "_run_" in the filename
  # This matches any model's run parameter file following the convention:
  # Examples: VMPA_setas_run_fishing_F_Trunk.prm, PugetSound_run.prm
  
  run_files <- list.files(master_dir, pattern = "_run_", full.names = FALSE)
  
  if (length(run_files) > 0) {
    # Return the first match (or implement more sophisticated selection if needed)
    return(run_files[1])
  }
  
  # Fallback: return NULL and let caller handle (or provide explicit filename)
  return(NULL)
}
```

### Step 2: Update `R/read_atlantis.R`
**Changes:** Remove hardcoded defaults, use helper function

**Before (Line 40-42):**
```R
read_atlantis <- function(path, prefix = NULL, fg.file, fishery, spatial = F, N_only = F,
                         txt.filename = "outputFolder/AMPS_OUTBiomIndx.txt",
                         run.filename = "PugetSound_run.prm",
```

**After:**
```R
read_atlantis <- function(path, prefix = NULL, fg.file, fishery, spatial = F, N_only = F,
                         txt.filename = NULL,
                         run.filename = NULL,
```

**Add logic after function signature (before line 44):**
```R
  # Generate filenames from prefix if not provided
  if (is.null(txt.filename) && !is.null(prefix)) {
    txt.filename <- get_biomass_txt_filename(prefix)
  } else if (is.null(txt.filename)) {
    # Fallback: search for any file matching pattern "*BiomIndx.txt"
    potential_files <- list.files(file.path(path, "outputFolder"), pattern = "BiomIndx\\.txt$", full.names = FALSE)
    if (length(potential_files) > 0) {
      txt.filename <- file.path("outputFolder", potential_files[1])
    } else {
      stop("Could not find biomass output file. Provide explicit txt.filename or ensure model outputs follow naming convention: *BiomIndx.txt")
    }
  }
  
  if (is.null(run.filename)) {
    # Generic pattern: Look for file with "_run_" in the name
    # Examples: VMPA_setas_run_fishing_F_Trunk.prm, PugetSound_run.prm
    run.filename <- get_run_filename(path)
    if (is.null(run.filename)) {
      stop("Could not find run parameter file. Provide explicit run.filename or ensure run file contains '_run_' in the filename.")
    }
  }
```

### Step 3: Update Documentation
**File:** `R/read_atlantis.R` (documentation section, lines 18-22)

**Before:**
```R
#' @param txt.filename Character.  Path to the biomass index text file,
#'   relative to \code{path}.  If \code{NULL} (default), automatically generated 
#'   from \code{prefix} using pattern: \code{<prefix>BiomIndx.txt}.
#'   Falls back to searching for files matching \code{*BiomIndx.txt} pattern.
#' @param run.filename Character.  Name of the run parameter file, relative to
#'   \code{path}.  If \code{NULL} (default), automatically located by searching
#'   for files containing \code{_run_} in the filename.
```

**After:**
```R
#' @param txt.filename Character.  Path to the biomass index text file,
#'   relative to \code{path}.  If \code{NULL} (default), automatically generated
#'   from \code{prefix} using pattern: \code{<prefix>BiomIndx.txt}.
#'   Falls back to searching for files matching \code{*BiomIndx.txt} pattern.
#' @param run.filename Character.  Name of the run parameter file, relative to
#'   \code{path}.  If \code{NULL} (default), automatically located by searching
#'   for files containing \code{_run_} in the filename.
```

### Step 4: Update Example in `R/read_atlantis.R`
**Lines 35-38:** Update documentation example to show dynamic behavior

---

## Files to Modify

| File | Changes | Priority |
|------|---------|----------|
| `R/get_output_filename.R` | CREATE NEW | 1 (Critical) |
| `R/read_atlantis.R` | Update defaults, add logic, update docs | 1 (Critical) |
| `R/is.stopped.R` | Update documentation examples | 2 (Minor) |
| `R/return_real_tstop.R` | Update documentation examples | 2 (Minor) |

---

## Testing Strategy

After implementation:

1. **Unit test** — `get_biomass_txt_filename()` with various prefixes:
   ```R
   get_biomass_txt_filename("outputFolder/outputSETAS")  # Should return "outputFolder/outputSETASBiomIndx.txt"
   get_biomass_txt_filename("outputFolder/AMPS")         # Should return "outputFolder/AMPSBiomIndx.txt"
   get_biomass_txt_filename("outputFolder/CustomModel")  # Should return "outputFolder/CustomModelBiomIndx.txt"
   ```

2. **Unit test** — `get_run_filename()` with various directory structures:
   ```R
   get_run_filename(master_dir)  # Should find any file with "_run_" in name
   # Examples: VMPA_setas_run_fishing_F_Trunk.prm, PugetSound_run.prm, model_run_config.prm
   ```

3. **Integration test** — Run calibration with:
   - ✅ Current model (should work with generic patterns)
   - ✅ Verify correct files are automatically located and read
   - ✅ Test fallback pattern search when prefix doesn't match

4. **Backward compatibility** — Ensure:
   - ✅ Explicitly passed `txt.filename` and `run.filename` still works
   - ✅ All existing models still function correctly

---

## Rollback Plan

If issues arise:
- Revert `R/read_atlantis.R` to explicit parameter passing
- Remove `R/get_output_filename.R`
- Code will work but requires explicit filename parameters

---

## Edge Cases to Handle

1. ✅ Prefix is NULL → Search for "*BiomIndx.txt" file pattern fallback
2. ✅ Prefix is `NULL` but `txt.filename` explicitly provided → Use provided filename
3. ✅ Prefix doesn't match any known output files → Fall back to searching for "*BiomIndx.txt" pattern
4. ✅ Subdirectory in prefix (e.g., `outputFolder/outputSETAS`) → Extract basename correctly
5. ✅ Run file not found → Error message with helpful guidance on naming convention "_run_"
6. ✅ Multiple files match pattern → Use first match (or implement prioritization if needed)

---

## Notes

- **Why create helper functions?** Makes logic reusable, testable, and model-agnostic
- **Why use generic patterns instead of hardcoding?** Supports ANY model that follows naming conventions:
  - Biomass files: `*BiomIndx.txt` pattern
  - Run files: Contains `_run_` in filename
  - Output prefix: Model name appended to output prefix
- **Why check basename of prefix?** Prefix can include path: `"outputFolder/outputSETAS"` → need just `"outputSETAS"`
- **Why search for "_run_" pattern?** This is a universal naming convention across models (SETAS: `*_run_*.prm`, AMPS: `*_run*.prm`)
- **Fallback search patterns?** If prefix-based generation fails, falls back to pattern search:
  - For biomass: Search for `*BiomIndx.txt`
  - For run file: Search for `*_run_*.prm` or `*_run*.prm`
