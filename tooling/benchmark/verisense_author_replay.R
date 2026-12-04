# Run Shimmer's unmodified R implementation with Maylor et al. Table 1.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 3)
source(args[1])
shake_root <- args[2]
oxford_root <- args[3]
metadata <- read.csv(file.path(shake_root, "metadata.csv"))
metadata <- metadata[metadata$device_Model %in% c("GTI9505", "XT1032"), ]
coefficients <- list(
  verisense_1 = c(3, 5, 15, -0.5, 4, 4, 0.001, 1.2),
  verisense_2 = c(4, 4, 20, -1, 4, 4, 0.01, 1.25)
)

replay <- function(samples, seconds_per_tick, coeffs) {
  samples <- samples[order(samples[, 1]), ]
  samples <- samples[!duplicated(samples[, 1]), ]
  seconds <- (samples[, 1] - samples[1, 1]) * seconds_per_tick
  # Do not interpolate across a second or more of missing sensor data.
  parts <- split(seq_along(seconds), cumsum(c(TRUE, diff(seconds) >= 1)))
  total <- 0
  windows <- 0
  for (indices in parts) {
    x <- seconds[indices]
    if (length(indices) < 2 || tail(x, 1) - x[1] < 1) next
    grid <- seq(x[1], tail(x, 1), by = 1 / 15)
    acc <- sapply(2:4, function(axis) {
      approx(x, samples[indices, axis], xout = grid)$y / 9.80665
    })
    result <- verisense_count_steps(acc, coeffs)
    if (anyNA(result) || !length(result)) stop("invalid Shimmer output")
    total <- total + sum(result)
    windows <- windows + length(result)
  }
  if (!windows) return(NA_real_)
  total
}

run <- function(samples, scale, coefficients) {
  as.character(tryCatch(replay(samples, scale, coefficients),
                        error = function(e) paste0("error: ", conditionMessage(e))))
}

cat("dataset,record,posture,truth,verisense_1,verisense_2\n")
for (i in seq_len(nrow(metadata))) {
  row <- metadata[i, ]
  samples <- as.matrix(read.table(file.path(shake_root, "acceleration", row$file_Name)))
  counts <- sapply(coefficients, function(coefs) run(samples, 1e-3, coefs))
  cat(paste(c("ShakeUnlock", row$file_Name, row$experimentalPosture, 0, counts), collapse = ","), "\n", sep = "")
}
for (path in sort(list.files(oxford_root, pattern = "[.]csv$", full.names = TRUE))) {
  samples <- as.matrix(read.csv(path, header = FALSE))
  truth <- tail(samples[, 6], 1) - samples[1, 6]
  counts <- sapply(coefficients, function(coefs) run(samples, 1e-9, coefs))
  cat(paste(c("Oxford", basename(path), "walking", truth, counts), collapse = ","), "\n", sep = "")
}
