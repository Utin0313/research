# --------------------------------------------------------------------------------------------------
# 01 - From frames to features: 1 frame becomes 1 row
# Input: math455/export_frames.py
# Output: math455/data/features.csv 
# 1 frame -> 1024 complex samples z = I + jQ at 200kHz, scaled to unit power.
# Obj: From the frame, we get 7 features (x1, x2, ..., x7) based on the proposal (i.e., n x 8 table)

# --------------------------------------------------------------------------------------------------

# -- Import library & default parameters --
library(tidyverse)

spf <- 1024  # samples/frame
fs  <- 200e3 # sample rate (Hz)

# -- Read the frame -- 
# A .f32 file holds float32 numbers I, Q, I, Q, ... (little-endians)
# readBin() reads them; each frame becomes 1 COLUMN of a 1024 x N matrix.

# Create a function for this
read_frames <- function(path) { 
  v <- readBin(path, 'double', n = file.size(path) / 4, size = 4, endian = 'little')
  return(matrix(complex(real = v[c(TRUE, FALSE)], imaginary = v[c(FALSE, TRUE)]), nrow = spf))
}

# -- Features --
# The frequency of each FFT bin; the upper half are the negative frequencies.
f_bins <- (0:(spf - 1)) * fs/spf
f_bins[f_bins >= fs/2] <- f_bins[f_bins >= fs/2] - fs 

frame_features <- function(z) {
  
  # The signal ~ 34 kHz wide, so most of 200 kHz is noise.
  # Low-pass first: zero the FFT bins with |f| > 20 kHz, transform back, and 
  # rescale to unit power. Features 1-6 use this filtered frame zb.
  
  Z      <- fft(z)  # Convert time domain to frequency domain using FFT
  Z_band <- Z 
  Z_band[abs(f_bins) > 20e3] <- 0 
  zb <- fft(Z_band, inverse = TRUE) / spf
  zb <- zb / sqrt(mean(Mod(zb)^2))  # 1/N sum_{i=1}^{N} |I(t)^2 + Q(t)^2|
  
  
  # (1)-(3) Spectral peak of z^k. Raising an M-PSK signal to the power M 
  # Removes the data and leaves a pure tone: one tall spike in the FFT.
  # Peak height / total = 1 for a pure tone, small for noise.
  # Padding with zeros (4x longer) gives a finer frequency grid, so the 
  # spike is not missed when it falls between two FFT bins. 
  peak <- function(k) {
    return(max(Mod(fft(c(zb^k, rep(0, 3 * spf))))) / sum(Mod(zb)^k))
  }
  
  P <- Mod(Z)^2                                 # Powwe spectrum of the FULL frame (for flatness)
  
  return(c(
    peak_x2  = peak(2),                          # BPSK
    peak_x4  = peak(4),                          # QPSK, 16QAM
    peak_x8  = peak(8),                          # 8PSK
    amp_sd   = sd(Mod(zb)),                      # 16QAM, noise vary; PSK, GFSK do not
    phase_sd = sd(Arg(zb)),                      # carrier phase unknown: expect useless (i.e., Arg() calc. phase angle)
    freq_sd  = sd(Arg(zb[-1] * Conj(zb[-spf]))), # instantaneous frequency (GFSK smooth)
    flatness = exp(mean(log(P))) / mean(P)  ))   # ~0.56 white noise, small for a signal 
} 

# -- Main (Built Table) --
# Apply(Z, 2, f) runs f on every clumn (frame); t() makes one row per frame.

Z <- read_frames('/Users/Public/Documents/research/math455/data/frames.f32')
labels <- read_csv('/Users/Public/Documents/research/math455/data/labels.csv', show_col_types = FALSE)

# Run frame_features() on every column (frame) of Z.
feats <- apply(Z, 2, frame_features)
dim(feats)                                       # 7 x 5796 (966 frames x 6 class = 5796)

# Flip it, so each frame is a ROW.
feats <- t(feats)
dim(feats)                                       # 5796 x 7

# Turn the matrix into a table. The column names (peak_x2, ...)
feats <- as_tibble(feats)
head(feats)

# Put the labels (split, class, frame_index) next to features.
features <- bind_cols(labels, feats)             
dim(features)                                    # 5766 x 10 (7 features + 3 labels columns (i.e., split, class, frame_index) = 10)
table(features$class, features$split)            # 966 frames per class

write_csv(features, '/Users/Public/Documents/research/math455/data/features.csv')




  
  

