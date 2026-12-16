#' Read a file with automatic retry on failure
#'
#' Wraps file reading operations with exponential backoff retry logic to handle
#' race conditions and I/O timing issues in parallel execution contexts.
#'
#' @param read_fn Function that performs the read operation. Should accept no arguments
#'   and return the read data.
#' @param max_retries Integer. Maximum number of retry attempts. Default: 5.
#' @param initial_delay Numeric. Initial delay between retries in seconds. Default: 0.1.
#' @param description Character. Description of what is being read (for error messages).
#'
#' @return The result of the read operation if successful.
#' @export
#'
#' @examples
#' \dontrun{
#'   data <- read_file_with_retry(
#'     function() utils::read.table("output.txt"),
#'     description = "output.txt"
#'   )
#' }
read_file_with_retry <- function(read_fn, max_retries = 5, initial_delay = 0.1, description = "file") {
  retry_delay <- initial_delay

  for (attempt in 1:max_retries) {
    result <- tryCatch({
      read_fn()
    }, error = function(e) {
      return(list(error = e, attempt = attempt))
    })

    # Check if the read was successful
    if (!is.list(result) || is.null(result$error)) {
      return(result)
    }

    # If this was the last attempt, stop with error
    if (attempt == max_retries) {
      stop("Failed to read ", description, " after ", max_retries, " attempts. ",
           "Last error: ", conditionMessage(result$error))
    }

    # Exponential backoff: 0.1s, 0.2s, 0.4s, 0.8s, 1.6s
    Sys.sleep(retry_delay * (2 ^ (attempt - 1)))
  }
}
