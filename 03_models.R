## 03 — The lasso and LDA on the 7 features
##
## Follows the class scripts:
##   12_ridge_lasso_basic.R            (glmnet, the lasso path, cv.glmnet)
##   09_discriminant_analysis_basic.R  (MASS::lda, decision regions, the confusion matrix)
##   10_cross_validation_and_bootstrap.R (k-fold CV by hand, boot())
##
##   1. The data: features.csv as a matrix x and a factor y for glmnet
##   2. The folds: 10 blocks in time
##   3. The lasso: the path (the picture from the notes)
##   4. Choosing lambda by 10-fold CV: the lasso
##   5. LDA: 10-fold CV by hand
##   6. The test frames: confusion matrices and accuracy (+ a picture of the matrices)
##   7. Decision regions: LDA on the two most important features
##   8. The bootstrap: a 95% interval for each test accuracy (+ a picture of all models)
##   9. Save
##
## Research questions:
##   (1) Can a few simple features predict which modulation was sent?
##   (2) Which features matter most?
## set.seed() makes the random numbers the same on every run.

library(tidyverse)
library(glmnet)     ## glmnet() and cv.glmnet(): the lasso (12)
library(boot)       ## boot(): the bootstrap (10)

set.seed(1)

class_levels  <- c('16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK')
feature_names <- c('peak_x2', 'peak_x4', 'peak_x8', 'amp_sd', 'phase_sd', 'freq_sd', 'flatness')


## ===========================================================================
## Part 1. The data: one row per frame, 7 features and the class
## ===========================================================================
features <- read_csv('/Users/Public/Documents/research/math455/data/features.csv',
                     show_col_types = FALSE)
features$class <- factor(features$class, levels = class_levels)

## train = first 90% of each recording in time (the CNN's train + val)
## test  = last 10%                            (the CNN's test frames)
train <- features[features$split != 'test', ]
test  <- features[features$split == 'test', ]

## Sort the training frames by class, then by time. Part 2 needs them in time order.
## order(a, b): sort by a, and by b inside each a.
train <- train[order(train$class, train$frame_index), ]

## As in class (12): glmnet does not take a formula, it wants a numeric matrix x and a
## response y. All 7 features are numbers already, so no model.matrix() is needed.
x <- as.matrix(train[, feature_names])
y <- train$class
x.test <- as.matrix(test[, feature_names])
y.test <- test$class
dim(x)                            ## 5214 7  (869 frames x 6 classes)
table(y, useNA = 'ifany')         ## about 869 in each class, and no <NA>
## Check: a class name in features.csv that is not in class_levels (a typo, like 'QFSK')
## becomes NA, and glmnet stops with "one multinomial class has 1 or 0 observations".
if (anyNA(y) || any(table(y) < 2)) {
  stop('a class is missing or NA: compare table(features$class) with class_levels')
}
dim(x.test)                       ## 582 7   (97 frames x 6 classes)

dir.create('/Users/Public/Documents/research/math455/figures', showWarnings = FALSE)
dir.create('/Users/Public/Documents/research/math455/results', showWarnings = FALSE)


## ===========================================================================
## Part 2. The folds: 10 blocks in time
## ===========================================================================
## In class (10) the folds were random:  fold <- sample(rep(1:k, length.out = n))
## That is fine when every row is a different car or player. Here the rows are frames cut
## from one recording: a frame is 5 ms long, so frame 500 looks almost the same as frames
## 499 and 501, and the transmitter repeats the same 5 s waveform. With random folds the
## near-copies of a held-out frame are in the training folds, and the CV error looks too good.
## So: within each class, cut the frames (in time order) into 10 consecutive blocks.
## Block i of every class = fold i.
k <- 10
fold <- numeric(nrow(train))
for (cl in class_levels) {
  rows <- which(train$class == cl)                        ## this class's frames, in time order
  fold[rows] <- ceiling(seq_along(rows) / length(rows) * k)  ## 1 1 1 ... 2 2 2 ... 10
}
table(train$class, fold)          ## every cell about 87; folds 1 to 10 only


## ===========================================================================
## Part 3. The lasso: the path (the picture from the notes)
## ===========================================================================
## As in class (12, Part 3), with one change, family = 'multinomial': y has 6 classes, so the
## model is logistic regression with one coefficient vector per class (softmax). The class
## example was linear regression ('gaussian', the default) on a numeric Salary.
## (Convergence warnings at small lambda are expected: the classes are nearly separable.)
lasso.mod <- suppressWarnings(glmnet(x, y, alpha = 1, family = 'multinomial'))

## lasso.mod$df: how many features are NOT zero (in at least one class) at each lambda.
lasso.mod$df                      ## 0 1 2 3 3 ...: the features leave 0 one at a time

## As in class (12, Part 3): standardized coefficients, beta_j * sd(x_j), so they compare.
## One difference: a multinomial fit has 6 coefficients per feature, one per class
## (lasso.mod$beta is a LIST of 6 matrices, 7 features x one column per lambda). To get ONE
## curve per feature, as in the notes, add up the 6 squared standardized coefficients and
## take the square root: the feature's overall size. It is 0 only when the feature is 0 in
## every class.
apply(x, 2, sd)                   ## the sd of each feature

size2 <- 0
for (cl in class_levels) {
  size2 <- size2 + (as.matrix(lasso.mod$beta[[cl]]) * apply(x, 2, sd))^2
}
lasso_coef <- sqrt(size2)         ## 7 rows (features) x one column per lambda

## The same steps as class (12, Part 3): one row per (feature, lambda).
lasso_paths <- data.frame(predictor = rownames(lasso_coef), lasso_coef) %>%
  pivot_longer(-predictor, names_to = 'step', values_to = 'coef') %>%
  mutate(log_lambda = rep(log(lasso.mod$lambda), times = nrow(lasso_coef)))
lasso_paths$predictor <- factor(lasso_paths$predictor, levels = feature_names)

gp_path <- ggplot(lasso_paths, aes(x = log_lambda, y = coef, colour = predictor)) +
  geom_line() +
  labs(x = 'log(lambda)', y = 'standardized coefficient (size over the 6 classes)',
       colour = NULL, title = 'Lasso') +
  theme_bw()
plot(gp_path)
ggsave('/Users/Public/Documents/research/math455/figures/03_lasso_path.png', gp_path,
       width = 7, height = 4.5, dpi = 150)
## From large lambda (right) to small, the features leave 0 one at a time. For a given
## lambda the others are EXACTLY 0: the lasso selects variables. The order they leave 0 =
## how important they are (research question 2).


## ===========================================================================
## Part 4. Choosing lambda by 10-fold CV: the lasso
## ===========================================================================
## As in class (12, Part 5), with three changes:
##   family = 'multinomial'  (6 classes, as in Part 3)
##   foldid = fold           (our time blocks from Part 2, instead of random folds)
##   type.measure = 'class'  (CV error = fraction of frames misclassified, instead of MSE)
cv.lasso <- suppressWarnings(
  cv.glmnet(x, y, alpha = 1, family = 'multinomial', foldid = fold, type.measure = 'class'))

png('/Users/Public/Documents/research/math455/figures/03_lasso_cv.png',
    width = 7, height = 4.5, units = 'in', res = 150)
plot(cv.lasso)                    ## CV error against log(lambda); dashed: lambda.min, lambda.1se
invisible(dev.off())
plot(cv.lasso)

lambda.lasso <- cv.lasso$lambda.min
lambda.lasso
min(cv.lasso$cvm)                 ## CV error at lambda.min


## The final model: coef(cv.lasso, s = ...) refits on all the training frames at that lambda.
## It is a list of 6 (one per class); sapply(..., as.numeric) makes it an 8 x 6 matrix.
b_min <- sapply(coef(cv.lasso, s = 'lambda.min'), as.numeric)
rownames(b_min) <- c('(Intercept)', feature_names)
round(b_min, 3)                   ## a row of 0s = a feature the lasso dropped for every class

## Research question 2: which features matter most?
## Standardized coefficients, beta_j * sd(x_j), as in class (12, Part 2), so the 7 compare.
## Then add up their size over the 6 classes.
## apply(x, 2, sd): the sd of each column.
std_min <- b_min[feature_names, ] * apply(x, 2, sd)
importance <- data.frame(feature = feature_names,
                         size = rowSums(abs(std_min)),
                         kept = rowSums(abs(std_min)) > 0)
importance[order(-importance$size), ]    ## largest first


## ===========================================================================
## Part 5. LDA: 10-fold CV by hand
## ===========================================================================
## LDA has no lambda to choose. The same 10 folds just estimate its error, so the lasso and
## LDA are compared on the same footing. This is kfold_manual() from class (10, Part 2),
## with the misclassification rate in place of the MSE.
f_all <- as.formula(paste('class ~', paste(feature_names, collapse = ' + ')))
f_all                             ## class ~ peak_x2 + peak_x4 + ... + flatness

lda_k <- numeric(k)
for (i in 1:k) {
  lda.fit <- MASS::lda(f_all, data = train[fold != i, ])
  lda_k[i] <- mean(predict(lda.fit, train[fold == i, ])$class != train$class[fold == i])
}
round(lda_k, 3)                   ## the error of each fold

cv_table <- data.frame(model = c('lasso', 'LDA'),
                       cv_error = c(min(cv.lasso$cvm),
                                    mean(lda_k)))
cv_table


## ===========================================================================
## Part 6. The test frames: confusion matrices and accuracy
## ===========================================================================
## Final model on all the training frames (as in class 12, Part 9: everything is chosen on
## the training frames; the test frames are used once, at the end).
lda.fit <- MASS::lda(f_all, data = train)

## predict(cv fit, newx, s = ..., type = 'class'): the predicted class at that lambda.
## It comes back as a 1-column matrix of text; [, 1] takes the column.
pred.lasso <- factor(predict(cv.lasso, x.test, s = 'lambda.min', type = 'class')[, 1],
                     levels = class_levels)
pred.lda <- predict(lda.fit, test)$class

## The confusion matrices (as in class 09). Rows: the true class.
table(true = y.test, predicted = pred.lasso)
table(true = y.test, predicted = pred.lda)

## As class 09 says: look at the rows, not only at the accuracy. The share of each true
## class that a model gets right (sensitivity) = the diagonal / the row sums.
sensitivity <- data.frame(
  lasso = diag(table(y.test, pred.lasso)) / rowSums(table(y.test, pred.lasso)),
  LDA   = diag(table(y.test, pred.lda))   / rowSums(table(y.test, pred.lda)))
round(sensitivity, 3)

## The two confusion matrices as one picture: one panel per model, one tile per
## (true, predicted) pair. The diagonal = right; anything off the diagonal = a mistake.
## NEW: as.data.frame(table(...)) turns a table into rows: true, predicted, Freq (the count).
conf <- rbind(data.frame(model = 'lasso', as.data.frame(table(true = y.test, predicted = pred.lasso))),
              data.frame(model = 'LDA', as.data.frame(table(true = y.test, predicted = pred.lda))))

conf$model <- factor(conf$model, levels = c('lasso', 'LDA'))

gp_conf <- ggplot(conf, aes(x = predicted, y = true, fill = Freq)) +
  geom_tile(colour = 'white') +
  geom_text(aes(label = Freq), size = 3) +
  scale_fill_gradient(low = 'white', high = 'steelblue') +
  scale_y_discrete(limits = rev(class_levels)) +     ## first class at the top, as in table()
  facet_wrap(~ model) +
  labs(title = 'Confusion matrices on the 582 test frames (rows: true class)') +
  theme_bw() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))
plot(gp_conf)
ggsave('/Users/Public/Documents/research/math455/figures/03_confusion.png', gp_conf,
       width = 8, height = 4, dpi = 150)

## The test accuracy of each model, side by side (as in class 09, Part 4, and 12, Part 9).
test_table <- data.frame(model = c('lasso', 'LDA'),
                         test_accuracy = c(mean(pred.lasso == y.test),
                                           mean(pred.lda == y.test)))
test_table


## ===========================================================================
## Part 7. Decision regions (as in class 09): LDA on the two most important features
## ===========================================================================
## Class 09 drew the decision regions with TWO predictors (petal length and width): a grid
## of points, each coloured by the class the model predicts there. We have 7 features, and
## a picture has 2 axes, so: refit LDA on the 2 features the lasso ranked highest (Part 4).
## This 2-feature fit is ONLY for the picture; the accuracies above come from the
## 7-feature model.
top2 <- importance$feature[order(-importance$size)][1:2]
top2
f_top2 <- as.formula(paste('class ~', paste(top2, collapse = ' + ')))

lda.2 <- MASS::lda(f_top2, data = train)

## A 200 x 200 grid over the range of the training frames (expand.grid: every combination).
## setNames(list(a, b), top2) names the two columns after the two features.
region_grid <- expand.grid(setNames(list(seq(min(x[, top2[1]]), max(x[, top2[1]]), length.out = 200),
                                         seq(min(x[, top2[2]]), max(x[, top2[2]]), length.out = 200)),
                                    top2))
region_grid$lda <- predict(lda.2, newdata = region_grid)$class

## NEW: .data[[name]] uses the column whose name is stored in a variable (here top2[1]).
gp_regions <- ggplot() +
  geom_raster(data = region_grid, aes(x = .data[[top2[1]]], y = .data[[top2[2]]], fill = lda),
              alpha = 0.3) +
  geom_point(data = test, aes(x = .data[[top2[1]]], y = .data[[top2[2]]], colour = class),
             size = 0.6) +
  labs(title = 'LDA decision regions on the two most important features; points: the test frames',
       fill = 'LDA predicts', colour = 'true class') +
  theme_bw()
plot(gp_regions)
ggsave('/Users/Public/Documents/research/math455/figures/03_decision_regions.png', gp_regions,
       width = 7.5, height = 5, dpi = 150)
## LDA's boundaries are straight lines: all classes share one covariance matrix (class 09).


## ===========================================================================
## Part 8. The bootstrap: a 95% interval for each test accuracy
## ===========================================================================
## As in class (10, Part 5): boot(data, statistic, R). The statistic takes the data and the
## row numbers of one resample, and returns what we want: here the 2 accuracies.
## correct: one row per test frame, TRUE where the model got it right.
correct <- data.frame(lasso = pred.lasso == y.test,
                      LDA   = pred.lda == y.test)

accuracy_statistic <- function(data, index) {
  colMeans(data[index, ])         ## the accuracy of each model on the resampled frames
}

boot_result <- boot(correct, accuracy_statistic, R = 1000)
boot_result                       ## t1* and t2*: lasso, LDA

## boot_result$t: 1000 rows (resamples) x 2 columns (models).
## The 2.5% and 97.5% quantiles of each column = the 95% interval.
## apply(m, 2, f) applies f to each column (12, Part 9).
ci <- apply(boot_result$t, 2, quantile, c(0.025, 0.975))
colnames(ci) <- names(correct)
round(ci, 3)
se <- apply(boot_result$t, 2, sd)       ## the bootstrap standard errors (10, Part 5)
names(se) <- names(correct)
round(se, 4)

## When a model makes NO errors, every resample is also 100%, so the bootstrap interval
## collapses to one point (1 to 1). Then use the exact binomial interval instead:
## binom.test(number right, number of frames). For 582 of 582 it is 0.994 to 1.
for (m in names(correct)) {
  if (all(correct[[m]])) {
    ci[, m] <- binom.test(sum(correct[[m]]), nrow(correct))$conf.int
  }
}
round(ci, 3)
## Neighbouring test frames are alike, so they are not independent, and these intervals are,
## if anything, too narrow.

## The test accuracy of each model, with its 95% interval.
## NEW: geom_errorbar(aes(ymin, ymax)) draws the interval.
test_table$lower <- ci[1, ]
test_table$upper <- ci[2, ]
test_table$model <- factor(test_table$model, levels = test_table$model)   ## keep this order

gp_acc <- ggplot(test_table, aes(x = model, y = test_accuracy)) +
  geom_point(size = 3) +
  geom_errorbar(aes(ymin = lower, ymax = upper), width = 0.2) +
  geom_text(aes(label = sprintf('%.3f', test_accuracy)), hjust = -0.4) +
  labs(x = NULL, y = 'test accuracy',
       title = 'Test accuracy with 95% intervals (582 test frames)') +
  theme_bw()
plot(gp_acc)
ggsave('/Users/Public/Documents/research/math455/figures/03_test_accuracy.png', gp_acc,
       width = 7, height = 4.5, dpi = 150)


## ===========================================================================
## Part 9. Save
## ===========================================================================
## 04_cnn_compare.R reads the columns true, lasso and LDA.
pred_test <- data.frame(frame_index = test$frame_index,
                        true  = y.test,
                        lasso = pred.lasso,
                        LDA   = pred.lda)

write_csv(cv_table, '/Users/Public/Documents/research/math455/results/cv_errors.csv')
write_csv(test_table, '/Users/Public/Documents/research/math455/results/test_accuracy.csv')
write_csv(pred_test, '/Users/Public/Documents/research/math455/results/simple_test_predictions.csv')