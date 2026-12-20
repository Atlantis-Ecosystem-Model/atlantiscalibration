#' Run the Atlantis model calibration
#'
#' Sets up a parallel cluster, exports the required objects and libraries to
#' each worker, and runs the AHR-ES optimisation algorithm via
#' \code{\link[calibrar]{calibrate}}.  The cluster is stopped on exit
#' regardless of whether optimisation succeeds or fails.
#'
#' @param calibration Named list returned by \code{\link{read_calibration}},
#'   with elements \code{setup}, \code{observed}, \code{forcing} (data frame
#'   with columns \code{paropt}, \code{parmin}, \code{parmax} and
#'   \code{parphase}), \code{objfn} (the objective function) and
#'   \code{control} (control parameters passed to
#'   \code{\link[calibrar]{calibrate}}, with at minimum \code{nCores}).
#'
#' @return The object returned by \code{\link[calibrar]{calibrate}}: a list
#'   with the optimised parameter vector, objective function value, and
#'   convergence diagnostics.  The results are also saved by \pkg{calibrar}
#'   in \code{<control$restart.file>.results}.
#' @export
#'
#' @examples
#' \dontrun{
#'   result <- run_calibration(calibration)
#' }
run_calibration <- function(calibration){


  run_dir <- here::here("RUN")
  dir.create(run_dir, showWarnings = FALSE)
  Sys.chmod(run_dir, mode = "0777", use_umask = FALSE)

  control  <- calibration$control
  objfn    <- calibration$objfn
  forcing  <- calibration$forcing
  observed <- calibration$observed
  setup    <- calibration$setup

  lbfgsb1 <- atlantiscalibration::start_cluster(control, objfn, forcing, observed, setup)

  # Ensure all RUN subdirectories have proper read/write permissions
  run_dirs <- list.dirs(run_dir, recursive = TRUE, full.names = TRUE)
  for (dir in run_dirs) {
    tryCatch(Sys.chmod(dir, mode = "0777", use_umask = FALSE), error = function(e) invisible(NULL))
  }

  # Save parameter files from final calibration run (i0 = best solution)
  track.path <- calibration$track.path
  if (!is.null(track.path)){
    all_files <- list.files(here::here("RUN", "i0"), full.names = FALSE, recursive = FALSE)
    if (length(all_files) > 0) {
      keep_track_prm(path = here::here("RUN", "i0"),
                     track.path = track.path,
                     files = all_files)
    }
  }

  return(lbfgsb1)

}
