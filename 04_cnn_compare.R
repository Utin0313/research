## 04 — The in-class models against the CNN
##
## Proposal: "CNNs can overfit. I will use a simple model on a few features ...
## and then compare that with what the CNN gets wrong."
##
## Both are tested on the same 582 test frames (last 10% of each recording).
## The CNN's predictions come from Python (math655/cnn_predict.py), in the same
## row order as the in-class models' predictions (checked below).
##
## Input:  math655/results/cnn_test_predictions.csv  (columns: true, cnn_pred)
##         math655/results/simple_test_predictions.csv (from 03_models.R)
## Output: math655/figures/04_accuracy.png, math655/results/accuracy_all_models.csv

library(tidyverse)

class_levels  <- c('16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK')
feature_names <- c('peak_x2', 'peak_x4', 'peak_x8', 'amp_sd', 'phase_sd', 'freq_sd', 'flatness')

cnn <- read_csv('/Users/Public/Documents/research/math455/results/cnn_test_predictions.csv', show_col_types = FALSE)
pred <- read_csv('/Users/Public/Documents/research/math455/results/simple_test_predictions.csv', show_col_types = FALSE)
stopifnot(all(cnn$true == pred$true))          ## same frames, same order
pred <- pred %>% mutate(CNN = cnn$cnn_pred)

## ---- accuracy ----
accuracy <- tibble(
  model = factor(models, levels = models),
  accuracy = sapply(models, function(m) mean(pred[[m]] == pred$true)))
accuracy

gp <- ggplot(accuracy, aes(x = model, y = accuracy, fill = model)) +
  geom_col() +
  geom_text(aes(label = sprintf('%.3f', accuracy)), vjust = -0.3) +
  geom_hline(yintercept = 1 / 6, linetype = 'dashed') +       ## guessing
  scale_y_continuous(limits = c(0, 1.05), breaks = seq(0, 1, 0.2)) +
  labs(x = NULL, title = 'Test accuracy: CNN vs the in-class models',
       subtitle = 'dashed: 1/6, the accuracy of guessing') +
  theme_bw() +
  theme(legend.position = 'none')
plot(gp)
ggsave('/Users/Public/Documents/research/math455/results/figures/04_accuracy.png', gp, width = 6, height = 4.5, dpi = 150)


## ---- per-class ----
## Sensitivity: the share of each true class that each model gets right.
## Shows WHICH modulations are hard, and whether the CNN and QDA struggle
## with the same ones.
sensitivity <- sapply(models, function(m) {
  tab <- table(factor(pred$true, class_levels), factor(pred[[m]], class_levels))
  return(diag(tab) / rowSums(tab))
})
round(sensitivity, 3)


## ---- cnn-errors ----
## The CNN's confusion matrix (rows: true class).
table(true = factor(pred$true, class_levels), CNN = factor(pred$CNN, class_levels))

## Frame by frame: does QDA get right the frames the CNN gets wrong?
table(CNN_right = pred$CNN == pred$true, QDA_right = pred$QDA == pred$true)


## ---- save ----
write_csv(accuracy, '/Users/Public/Documents/research/math455/results/accuracy_all_models.csv')