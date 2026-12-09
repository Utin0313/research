# 03 - Lasso logistic regression, LDA, and QDA
#
# Research questions:
#   (1) Can a few simple features predict which modulation was sent?
#   (2) Which features matter most?
#
# Data (the same frames and split as the CNN):
#   train = first 90% of each recording in time (the CNN's train + val)
#   test  = last 10%                            (the CNN's test frames)
#
# Input: math455/data/features.csv
# Output: figure in math455/figures, tables in math455/results

# -- Import library & default parameters --
library(tidyverse)
library(glmnet)

set.seed(455) # fixed seeds (i.e., for rerun purposes)

class_levels  <- c('16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK')
feature_names <- c('peak_x2', 'peak_x4', 'peak_x8', 'amp_sd', 'phase_sd', 'freq_sd', 'flatness')

features <- read_csv('/Users/Public/Documents/research/math455/data/features.csv', show_col_types = FALSE) %>% 
  mutate(class = factor(class, levels = class_levels))

train <- features %>% filter(split != 'test')
test  <- features %>% filter(split == 'test')

x_train <- as.matrix(train[, feature_names])  
x_test  <- as.matrix(test[, feature_names])

dir.create('/Users/Public/Documents/research/math455/figures', showWarnings =  FALSE)
dir.create('/Users/Public/Documents/research/math455/results', showWarnings =  FALSE)

## ---- folds ----
## Neighbouring frames are almost identical, and the transmitter repeats the
## same 5 s waveform. A random split would put copies of the test frames in the
## training set. So the 10 CV folds are BLOCKS IN TIME: within each class,
## frames are cut into 10 consecutive blocks; block j of every class = fold j.
K <- 10
folds <- ceiling(train$frame_index / max(train$frame_index) * K)
table(train$class, folds)


## ---- lasso ----
## Multinomial logistic regression with the lasso penalty.
## cv.glmnet() picks lambda by 10-fold CV, using our time-blocked folds.
## (Convergence warnings at small lambda are expected: the classes are nearly
## separable, so the unpenalised coefficients run off to infinity.)
cv_lasso <- suppressWarnings(
  cv.glmnet(x_train, train$class, family = 'multinomial',
            foldid = folds, type.measure = 'class'))

png('math655/figures/03_lasso_cv.png', width = 7, height = 4.5, units = 'in', res = 150)
plot(cv_lasso)          ## CV error vs log(lambda); dashed: lambda.min, lambda.1se
invisible(dev.off())

## Coefficients at lambda.1se (simplest model within 1 SE of the best).
## A row of zeros = a feature the lasso dropped for every class.
coefs <- sapply(coef(cv_lasso, s = 'lambda.1se'), as.numeric)
rownames(coefs) <- c('(Intercept)', feature_names)
round(coefs, 2)
kept <- feature_names[rowSums(abs(coefs[feature_names, ])) > 0]
kept


## ---- lda-qda-cv ----
## LDA and QDA have no tuning parameter; the same 10-fold loop just estimates
## their error, so all three models are compared on an equal footing.
cv_error <- function(fit_fun, formula, data, folds) {
  wrong <- rep(NA, nrow(data))
  for (j in 1:K) {
    fit <- fit_fun(formula, data = data[folds != j, ])
    pred <- predict(fit, data[folds == j, ])$class
    wrong[folds == j] <- pred != data$class[folds == j]
  }
  return(mean(wrong))
}

f_all <- as.formula(paste('class ~', paste(feature_names, collapse = ' + ')))

cv_table <- tibble(
  model = c('lasso', 'LDA', 'QDA'),
  cv_error = c(cv_lasso$cvm[cv_lasso$lambda == cv_lasso$lambda.1se],
               cv_error(MASS::lda, f_all, train, folds),
               cv_error(MASS::qda, f_all, train, folds)))
cv_table


## ---- test ----
## Final models on all the training frames, then predict the test frames.
lda_fit <- MASS::lda(f_all, data = train)
qda_fit <- MASS::qda(f_all, data = train)

pred_test <- tibble(
  true  = test$class,
  lasso = factor(predict(cv_lasso, x_test, s = 'lambda.1se', type = 'class')[, 1],
                 levels = class_levels),
  LDA   = predict(lda_fit, test)$class,
  QDA   = predict(qda_fit, test)$class)


## ---- bootstrap ----
## 95% bootstrap interval for each test accuracy: resample the 582 test frames
## with replacement 1000 times. (Neighbouring frames are alike, so the frames
## are not independent and these intervals are, if anything, too narrow.)
for (m in c('lasso', 'LDA', 'QDA')) {
  correct <- pred_test[[m]] == pred_test$true
  boot_acc <- replicate(1000, mean(sample(correct, replace = TRUE)))
  ci <- quantile(boot_acc, c(0.025, 0.975))
  cat(sprintf('%-5s test accuracy %.3f  95%% CI [%.3f, %.3f]\n', m, mean(correct), ci[1], ci[2]))
}


## ---- confusion ----
## Confusion matrix (rows: true class) and, from it, per class:
##   sensitivity = right / all frames of that class      (row sums)
##   precision   = right / all frames CALLED that class   (column sums)
##   F1          = 2 precision sensitivity / (precision + sensitivity)
per_class <- function(pred, truth) {
  tab <- table(true = truth, predicted = pred)
  sens <- diag(tab) / rowSums(tab)
  prec <- diag(tab) / pmax(colSums(tab), 1)
  f1 <- ifelse(sens + prec == 0, 0, 2 * prec * sens / (prec + sens))
  print(tab)
  return(round(data.frame(sensitivity = sens, precision = prec, F1 = f1), 3))
}
for (m in c('lasso', 'LDA', 'QDA')) {
  cat('\n====', m, '====\n')
  print(per_class(pred_test[[m]], pred_test$true))
}



## ---- save ----
write_csv(cv_table, 'math655/results/cv_errors.csv')
write_csv(pred_test, 'math655/results/simple_test_predictions.csv')

