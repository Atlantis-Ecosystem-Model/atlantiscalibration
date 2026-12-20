#' Find Biomass Output File by Pattern
#'
#' Locates the biomass output file by searching for files matching the
#' \code{*BiomIndx.txt} pattern. This is a universal naming convention
#' across different Atlantis models.
#'
#' @param path Character. Directory path to search for the biomass output file.
#' @param output.dir Character. Output subdirectory name. Default: \code{"outputFolder"}.
#'
#' @return Character. Full path to the biomass output file, or \code{NULL} if not found.
#' @keywords internal
#'
#' @examples
#' \dontrun{
#'   get_biomass_txt_filename("path/to/run")  # Returns "outputFolder/outputSETASBiomIndx.txt"
#'   # or any file matching *BiomIndx.txt pattern
#' }
get_biomass_txt_filename <- function(path, output.dir = "outputFolder") {
  if (is.null(path) || !dir.exists(path)) {
    return(NULL)
  }

  output_path <- file.path(path, output.dir)
  if (!dir.exists(output_path)) {
    return(NULL)
  }

  # Generic pattern: search for ANY file matching "*BiomIndx.txt"
  # Works for any model that follows the convention of naming biomass outputs with "BiomIndx.txt"
  biomass_files <- list.files(output_path, pattern = "BiomIndx\\.txt$", full.names = FALSE)

  if (length(biomass_files) > 0) {
    # Return the first match
    return(file.path(output.dir, biomass_files[1]))
  }

  # No matching file found
  return(NULL)
}


#' Find Run Parameter File by Pattern
#'
#' Locates the run parameter file by searching for files containing \code{"_run_"}
#' in the filename. This is a universal naming convention across different Atlantis models.
#'
#' @param master_dir Character. Directory to search for run files. Default: current directory.
#'
#' @return Character. Filename of the first file matching the pattern, or \code{NULL} if not found.
#' @keywords internal
#'
#' @examples
#' \dontrun{
#'   get_run_filename("path/to/model/files")
#'   # May return: "VMPA_setas_run_fishing_F_Trunk.prm" or "PugetSound_run.prm"
#' }
get_run_filename <- function(master_dir = ".") {
  if (!dir.exists(master_dir)) {
    return(NULL)
  }

  # Generic pattern: search for file containing "_run_" in the filename
  # This matches any model's run parameter file following the convention:
  # Examples: VMPA_setas_run_fishing_F_Trunk.prm, PugetSound_run.prm, model_run_config.prm
  run_files <- list.files(master_dir, pattern = "_run_", full.names = FALSE)

  if (length(run_files) > 0) {
    # Return the first match (or implement more sophisticated selection if needed)
    return(run_files[1])
  }

  # No matching file found
  return(NULL)
}
