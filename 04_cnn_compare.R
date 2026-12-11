## 04 — The in-class models (lasso, LDA) against the CNN
##
## Proposal: "CNNs can overfit. I will use a simple model on a few features ...
## and then compare that with what the CNN gets wrong."
##
## All are tested on the same 582 test frames (last 10% of each recording).
## The CNN's predictions come from Python (math455/cnn_predict.py), in the same
## row order as the in-class models' predictions (checked below).
##
## Input:  math455/results/cnn_test_predictions.csv     (columns: true, cnn_pred)
##         math455/results/simple_test_predictions.csv  (from 03_models.R)
## Output: math455/figures/04_accuracy.png, math455/results/accuracy_all_models.csv

library(tidyverse)

class_levels <- c('16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK')
models <- c('CNN', 'lasso', 'LDA')


cnn  <- read_csv('/Users/Public/Documents/research/math455/results/cnn_test_predictions.csv', show_col_types = FALSE)
pred <- read_csv('/Users/Public/Documents/research/math455/results/simple_test_predictions.csv', show_col_types = FALSE)

## Same frames, same order: the same number of rows and the same true class in every row.
## (If cnn_predict.py also writes frame_index, compare that too: it pins down each frame.)
stopifnot(nrow(cnn) == nrow(pred), all(cnn$true == pred$true))
if ('frame_index' %in% names(cnn)) stopifnot(all(cnn$frame_index == pred$frame_index))
pred$CNN <- cnn$cnn_pred


## ---- accuracy ----
## The fraction of test frames each model gets right (as in class 09, Part 4).
accuracy <- data.frame(model = factor(models, levels = models),
                       accuracy = c(mean(pred$CNN == pred$true),
                                    mean(pred$lasso == pred$true),
                                    mean(pred$LDA == pred$true)))
accuracy

## A 95% interval for each: the exact binomial interval, binom.test(number right, n).
## (It also works when a model makes no errors, where the bootstrap collapses to one point.)
n_test <- nrow(pred)
accuracy$lower <- NA
accuracy$upper <- NA
for (i in 1:nrow(accuracy)) {
  n_right <- round(accuracy$accuracy[i] * n_test)
  accuracy[i, c('lower', 'upper')] <- binom.test(n_right, n_test)$conf.int
}
accuracy

gp <- ggplot(accuracy, aes(x = model, y = accuracy, fill = model)) +
  geom_col() +
  geom_errorbar(aes(ymin = lower, ymax = upper), width = 0.15) +
  geom_text(aes(label = sprintf('%.3f', accuracy)), vjust = -1.2) +
  geom_hline(yintercept = 1 / 6, linetype = 'dashed') +       ## guessing
  scale_y_continuous(limits = c(0, 1.1), breaks = seq(0, 1, 0.2)) +
  labs(x = NULL, title = 'Test accuracy: CNN vs the in-class models',
       subtitle = 'bars: 95% intervals; dashed: 1/6, the accuracy of guessing') +
  theme_bw() +
  theme(legend.position = 'none')
plot(gp)

ggsave('/Users/Public/Documents/research/math455/figures/04_accuracy.png', gp, width = 6, height = 4.5, dpi = 150)


## ---- per-class ----
## Sensitivity: the share of each true class that each model gets right (row of the
## confusion matrix: diagonal / row total). Shows WHICH modulations are hard.
sensitivity <- sapply(models, function(m) {
  tab <- table(factor(pred$true, class_levels), factor(pred[[m]], class_levels))
  return(diag(tab) / rowSums(tab))
})
round(sensitivity, 3)


## ---- cnn-errors ----
## The CNN's confusion matrix (rows: true class).
table(true = factor(pred$true, class_levels), CNN = factor(pred$CNN, class_levels))

## Frame by frame: does LDA get right the frames the CNN gets wrong?
table(CNN_right = pred$CNN == pred$true, LDA_right = pred$LDA == pred$true)


## ---- save ----
write_csv(accuracy, '/Users/Public/Documents/research/math455/results/accuracy_all_models.csv')

