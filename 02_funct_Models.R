# 02_funct_Models.R
# Helper functions shared by the model files (40_LogisticRegressionModel.RMD,
# 42_RandomForestModel.Rmd, 44_KNNModel.Rmd and 50_ModelComparison.Rmd), so
# that all models use exactly the same data, the same train/test split and the
# same metrics.
#
# Requires the packages loaded by 00_requirements.R (tidyverse, pROC, class).


# Demographic predictors used by both models. Party identification is left
# out on purpose: it almost reproduces the vote (see 31_DataVisualization.Rmd),
# so it would hide the role of the demographic characteristics.
demographic_vars <- c("age", "gender", "race", "education_level", "social_class")

# Colors for the two models in comparison plots (different from the party
# colors in 01_funct_Plots.R, so a model is never confused with a party).
model_colors <- c("Logistic regression" = "#f47230", "Random forest" = "#6a4ce2",
                  "KNN" = "#1b9e77")


# make_model_data()
# Keeps the outcome, the demographic predictors and party_id, drops
# respondents with a missing value in any of them (complete cases) and adds
# a 0/1 outcome vote_dem (Democrat = 1, Republican = 0).
# Input:  data - the processed data (anes_processed)
# Output: a data frame with one row per complete respondent
make_model_data <- function(data) {
  data %>%
    select(vote_pres, all_of(demographic_vars), party_id) %>%
    filter(if_all(everything(), ~ !is.na(.x))) %>%
    mutate(vote_dem = ifelse(vote_pres == "Democrat", 1, 0))
}


# split_train_test()
# Random 80% / 20% train/test split with a fixed seed, so every file that
# calls it gets the same training and test respondents.
# Output: a list with elements train and test
split_train_test <- function(data, train_share = 0.8, seed = 107) {
  set.seed(seed)
  train_rows <- sample(seq_len(nrow(data)), size = round(train_share * nrow(data)))
  list(train = data[train_rows, ], test = data[-train_rows, ])
}


# cv_probabilities()
# k-fold cross-validation on a data set (normally the training data). The
# data are split into k folds; each fold is predicted by a model fit on the
# other k - 1 folds. This gives an honest estimate of accuracy using only the
# training data.
# Inputs:
#   data         - data frame to cross-validate on
#   fit_predict  - function(train, newdata) returning P(Democrat) for newdata
#   k, seed      - number of folds and random seed
# Output: vector of out-of-fold predicted probabilities, one per row of data
cv_probabilities <- function(data, fit_predict, k = 10, seed = 107) {
  set.seed(seed)
  folds <- sample(rep(seq_len(k), length.out = nrow(data)))
  prob <- numeric(nrow(data))
  for (f in seq_len(k)) {
    prob[folds == f] <- fit_predict(data[folds != f, ], data[folds == f, ])
  }
  prob
}


# classification_metrics()
# Accuracy, sensitivity (share of Democratic voters predicted correctly),
# specificity (share of Republican voters predicted correctly) and the area
# under the ROC curve (AUC), using a 0.5 cutoff on the predicted probability.
# Inputs:
#   prob_dem - predicted probability of a Democratic vote
#   actual   - the actual vote (factor with levels Democrat, Republican)
# Output: a one-row data frame
classification_metrics <- function(prob_dem, actual) {
  pred <- ifelse(prob_dem >= 0.5, "Democrat", "Republican")
  data.frame(
    n           = length(actual),
    accuracy    = mean(pred == actual),
    sensitivity = mean(pred[actual == "Democrat"] == "Democrat"),
    specificity = mean(pred[actual == "Republican"] == "Republican"),
    auc         = as.numeric(pROC::auc(actual, prob_dem,
                                       levels = c("Republican", "Democrat"),
                                       direction = "<", quiet = TRUE))
  )
}


# confusion_table()
# Confusion matrix of predicted vs. actual vote with a 0.5 cutoff.
confusion_table <- function(prob_dem, actual) {
  pred <- factor(ifelse(prob_dem >= 0.5, "Democrat", "Republican"),
                 levels = c("Democrat", "Republican"))
  table(Predicted = pred, Actual = actual)
}


# plot_confusion()
# Heat-map style chart of one or more confusion matrices. Each cell shows the
# count and the percent of that actual group (so the diagonal cells are the
# sensitivity and the specificity).
# Inputs:
#   prob_dem - predicted probabilities, or a named list of them (one per
#              model) to draw the models side by side
#   actual   - the actual vote
#   title    - plot title
plot_confusion <- function(prob_dem, actual, title) {
  if (!is.list(prob_dem)) prob_dem <- list(Model = prob_dem)
  
  cells <- map_dfr(names(prob_dem), function(m) {
    as.data.frame(confusion_table(prob_dem[[m]], actual)) %>%
      mutate(model = factor(m, levels = names(prob_dem)))
  }) %>%
    group_by(model, Actual) %>%
    mutate(pct = Freq / sum(Freq)) %>%
    ungroup()
  
  p <- ggplot(cells, aes(x = Actual, y = Predicted, fill = pct)) +
    geom_tile(color = "white", linewidth = 1) +
    geom_text(aes(label = paste0(Freq, "\n(", sprintf("%.1f", 100 * pct), "%)"),
                  color = pct > 0.5), size = 3.2) +
    scale_color_manual(values = c(`TRUE` = "white", `FALSE` = "grey15"), guide = "none") +
    scale_fill_gradient(low = "#f0f0f0", high = "#4d4d4d", limits = c(0, 1),
                        labels = scales::percent, name = "Share of\nactual group") +
    scale_y_discrete(limits = c("Republican", "Democrat")) +
    labs(title = title, x = "Actual vote", y = "Predicted vote",
         caption = "Percent = share of the actual group (column); the diagonal shows sensitivity and specificity.") +
    theme_minimal()
  
  if (length(prob_dem) > 1) p <- p + facet_wrap(~ model)
  p
}


# Labels for the predictors in plots and tables
var_labels <- c(race = "Race / ethnicity", education_level = "Education",
                gender = "Gender", social_class = "Social class", age = "Age")


# plot_odds_ratios()
# Odds ratio plot with 95% confidence intervals for a logistic regression.
# Input: or_table - data frame with columns term, OR, `2.5 %`, `97.5 %`,
#        p_value (made in 40_LogisticRegressionModel.RMD)
plot_odds_ratios <- function(or_table, title) {
  or_table %>%
    mutate(
      variable = case_when(
        str_starts(term, "gender") ~ "Gender",
        str_starts(term, "race") ~ "Race / ethnicity",
        str_starts(term, "education_level") ~ "Education",
        str_starts(term, "social_class") ~ "Social class",
        TRUE ~ "Age"
      ),
      label = str_remove(term, "^(gender|race|education_level|social_class)"),
      label = ifelse(label == "age", "Age (per year)", label),
      direction = ifelse(OR > 1, "Higher odds of Democratic vote",
                         "Higher odds of Republican vote"),
      significant = p_value < 0.05
    ) %>%
    ggplot(aes(x = OR, y = reorder(label, OR), color = direction)) +
    geom_vline(xintercept = 1, linetype = "dashed", color = "grey50") +
    geom_errorbarh(aes(xmin = `2.5 %`, xmax = `97.5 %`), height = 0.25) +
    geom_point(aes(shape = significant), size = 2.3) +
    scale_x_log10() +
    scale_color_manual(values = c("Higher odds of Democratic vote" = "#2166AC",
                                  "Higher odds of Republican vote" = "#B2182B")) +
    scale_shape_manual(values = c(`TRUE` = 16, `FALSE` = 1),
                       labels = c(`TRUE` = "p < .05", `FALSE` = "p >= .05")) +
    facet_grid(variable ~ ., scales = "free_y", space = "free_y") +
    labs(title = title, x = "Odds ratio (log scale) with 95% CI", y = NULL,
         color = NULL, shape = NULL) +
    theme_minimal() +
    theme(legend.position = "bottom", legend.box = "vertical",
          strip.text.y = element_text(angle = 0))
}


# plot_predicted_prob()
# Predicted probability of a Democratic vote by education, one panel per race,
# with a 95% confidence band.
# Input: typical - data frame with education_level, race, prob, lower, upper
#        (made in 40_LogisticRegressionModel.RMD)
plot_predicted_prob <- function(typical, subtitle) {
  ggplot(typical, aes(x = education_level, y = prob, group = race)) +
    geom_hline(yintercept = 0.5, linetype = "dashed", color = "grey50") +
    geom_ribbon(aes(ymin = lower, ymax = upper), fill = "grey80", alpha = 0.6) +
    geom_line(color = "#2166AC", linewidth = 0.8) +
    geom_point(color = "#2166AC", size = 2) +
    facet_wrap(~ race, nrow = 2, labeller = label_wrap_gen(width = 22)) +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
    scale_x_discrete(labels = c("< HS", "HS/GED", "College/\nAssoc.", "Bachelor's+")) +
    labs(title = "Predicted Probability of a Democratic Vote by Education and Race",
         subtitle = subtitle, x = "Education level", y = "Predicted P(Democratic vote)") +
    theme_minimal() +
    theme(axis.text.x = element_text(size = 7))
}


# plot_importance()
# Bar chart of random forest permutation importance (mean decrease in accuracy).
# Input: rf_importance - data frame with columns variable, MeanDecreaseAccuracy
plot_importance <- function(rf_importance) {
  rf_importance %>%
    mutate(variable = var_labels[variable]) %>%
    ggplot(aes(x = MeanDecreaseAccuracy, y = reorder(variable, MeanDecreaseAccuracy))) +
    geom_col(fill = model_colors[["Random forest"]], width = 0.6) +
    geom_text(aes(label = round(MeanDecreaseAccuracy, 1),
                  hjust = ifelse(MeanDecreaseAccuracy >= 0, -0.2, 1.2)), size = 3.3) +
    geom_vline(xintercept = 0, color = "grey40") +
    scale_x_continuous(expand = expansion(mult = 0.15)) +
    labs(title = "Random Forest Variable Importance",
         x = "Mean decrease in accuracy (scaled permutation importance)", y = NULL) +
    theme_minimal()
}


# plot_model_accuracy()
# Grouped bar chart of accuracy for all models on the training and test data,
# with the baseline (always predict Democrat) as a dashed line.
# Input: comparison - data frame with columns model, data, accuracy
plot_model_accuracy <- function(comparison, baseline) {
  ggplot(comparison, aes(x = data, y = accuracy, fill = model)) +
    geom_col(position = position_dodge(width = 0.75), width = 0.7) +
    geom_text(aes(label = paste0(round(100 * accuracy, 1), "%")),
              position = position_dodge(width = 0.75), vjust = -0.4, size = 3.2) +
    geom_hline(yintercept = baseline, linetype = "dashed", color = "grey40") +
    scale_fill_manual(values = model_colors) +
    scale_y_continuous(labels = scales::percent, limits = c(0, 0.8)) +
    labs(title = "Accuracy of the Models (Demographics Only)",
         subtitle = paste0("Dashed line = baseline of always predicting Democrat (",
                           round(100 * baseline, 1), "% of the test data)"),
         x = NULL, y = "Accuracy", fill = NULL) +
    theme_minimal() +
    theme(legend.position = "bottom")
}


# plot_roc()
# ROC curves of several models on the same data.
# Input: roc_list - named list of pROC "roc" objects (one per model)
plot_roc <- function(roc_list, title = "ROC Curves on the Test Data") {
  roc_data <- map_dfr(names(roc_list), function(m) {
    r <- roc_list[[m]]
    data.frame(model = paste0(m, " (AUC = ", sprintf("%.3f", as.numeric(auc(r))), ")"),
               fpr = 1 - r$specificities, tpr = r$sensitivities)
  }) %>%
    arrange(model, fpr, tpr)
  
  ggplot(roc_data, aes(x = fpr, y = tpr, color = model)) +
    geom_abline(linetype = "dashed", color = "grey60") +
    geom_step(linewidth = 0.8) +
    scale_color_manual(values = setNames(unname(model_colors[names(roc_list)]),
                                         unique(roc_data$model))) +
    coord_equal() +
    labs(title = title, x = "False positive rate (1 - specificity)",
         y = "True positive rate (sensitivity)", color = NULL) +
    theme_minimal() +
    theme(legend.position = "bottom", legend.direction = "vertical")
}


# ---------------------------------------------------------------------------
# K-nearest neighbors (KNN) helpers, used by 44_KNNModel.Rmd
# ---------------------------------------------------------------------------

# make_knn_matrix()
# Turns the predictors into a numeric matrix for KNN, which uses Euclidean
# distance. Categorical predictors are one-hot encoded (one 0/1 column per
# category) and age is min-max scaled to [0, 1] using the TRAINING data's
# min and max, so age does not dominate the distance and no test data leak in.
# Inputs:
#   data       - data frame with the predictor columns (no missing values)
#   predictors - character vector of predictor names
#   age_range  - c(min, max) of age in the training data
# Output: numeric matrix with one row per respondent
make_knn_matrix <- function(data, predictors, age_range) {
  factor_vars <- setdiff(predictors, "age")
  x <- model.matrix(
    as.formula(paste("~", paste(factor_vars, collapse = " + "), "- 1")),
    data = data,
    contrasts.arg = lapply(data[factor_vars], contrasts, contrasts = FALSE)
  )
  if ("age" %in% predictors) {
    x <- cbind(age_scaled = (data$age - age_range[1]) / (age_range[2] - age_range[1]), x)
  }
  x
}


# knn_prob()
# Fits KNN on `train` and returns the predicted probability of a Democratic
# vote for `newdata`: the share of the k nearest training respondents who
# voted Democratic. It has the same form as the fit_predict functions used by
# cv_probabilities(), so KNN can be cross-validated the same way as the other
# models.
# Inputs:
#   train, newdata - data frames with vote_pres and the predictors
#   k              - number of neighbors
#   predictors     - predictor names (default: the five demographics)
# Output: numeric vector of P(Democrat), one per row of newdata
knn_prob <- function(train, newdata, k, predictors = demographic_vars) {
  age_range <- range(train$age)
  pred <- class::knn(make_knn_matrix(train, predictors, age_range),
                     make_knn_matrix(newdata, predictors, age_range),
                     cl = train$vote_pres, k = k, prob = TRUE)
  win_share <- attr(pred, "prob") # share of neighbor votes for the predicted class
  ifelse(pred == "Democrat", win_share, 1 - win_share)
}


# cv_knn_accuracy()
# Chooses k by 10-fold cross-validation on the training data: for each k,
# every fold is predicted by KNN fit on the other folds, and the accuracy is
# averaged over folds. The test data are not used.
# Inputs:
#   data       - training data
#   k_grid     - values of k to try (odd values avoid tied votes)
#   predictors - predictor names
#   n_folds, seed - number of folds and random seed
# Output: data frame with columns k, cv_accuracy and cv_se (standard error
#         across folds)
cv_knn_accuracy <- function(data, k_grid, predictors = demographic_vars,
                            n_folds = 10, seed = 107) {
  set.seed(seed)
  folds <- sample(rep(seq_len(n_folds), length.out = nrow(data)))
  map_dfr(k_grid, function(k) {
    fold_acc <- sapply(seq_len(n_folds), function(f) {
      prob <- knn_prob(data[folds != f, ], data[folds == f, ], k, predictors)
      mean(ifelse(prob >= 0.5, "Democrat", "Republican") == data$vote_pres[folds == f])
    })
    data.frame(k = k, cv_accuracy = mean(fold_acc), cv_se = sd(fold_acc) / sqrt(n_folds))
  })
}


# gvif_table()
# Generalized variance inflation factors (GVIF) for the terms of a fitted
# model, to check for multicollinearity. For a factor with several dummy
# columns, GVIF^(1/(2*df)) is comparable to the square root of an ordinary VIF;
# values near 1 mean a predictor is almost unrelated to the others, and values
# above about 2.2 (VIF above 5) are usually seen as a problem.
# Input:  model - a fitted glm (or lm)
# Output: data frame with columns term, df, GVIF and adj_GVIF
gvif_table <- function(model) {
  X <- model.matrix(model)
  assign <- attr(X, "assign")[-1]
  R <- cor(X[, -1])
  terms_used <- attr(terms(model), "term.labels")
  map_dfr(seq_along(terms_used), function(j) {
    cols <- assign == j
    gvif <- det(R[cols, cols, drop = FALSE]) * det(R[!cols, !cols, drop = FALSE]) / det(R)
    data.frame(term = terms_used[j], df = sum(cols), GVIF = gvif,
               adj_GVIF = gvif^(1 / (2 * sum(cols))))
  })
}
