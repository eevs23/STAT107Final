# 01_funct_Plots.R
# Helper functions for the preliminary visualizations and tests of the
# 2024 presidential vote analysis.
#
# Requires the tidyverse (dplyr, ggplot2, stringr) and scales, which are
# installed and loaded by 00_requirements.R.
# All functions expect the cleaned data frame `anes_cleaned`
# (see 11_DataCleaning.Rmd), which has a `vote_pres` column
# with the values "Democrat" and "Republican".


# Colors used for every vote plot in the project (same colors as the
# plots at the top of 13_Analysis.Rmd).
vote_colors <- c(Democrat = "#2166AC", Republican = "#B2182B")


# plot_vote_share()
# Stacked 100% bar chart of presidential vote share within each category of
# one categorical variable. The number of respondents in each category is
# printed under its label so small groups can be recognized.
# Inputs:
#   data  - data frame with a `vote_pres` column (e.g. anes_cleaned)
#   var   - name of the categorical variable, as a string (e.g. "race")
#   title - plot title
#   xlab  - label for the x axis
#   order - optional character vector giving the order of the categories
# Output: a ggplot object (print it, or let the Rmd chunk display it)
plot_vote_share <- function(data, var, title, xlab, order = NULL) {
  plot_data <- data %>% filter(!is.na(.data[[var]]))
  
  if (!is.null(order)) {
    plot_data[[var]] <- factor(plot_data[[var]], levels = order)
  }
  
  group_counts <- table(plot_data[[var]])
  
  ggplot(plot_data, aes(x = .data[[var]], fill = vote_pres)) +
    geom_bar(position = "fill") +
    scale_x_discrete(
      labels = function(x) {
        paste0(stringr::str_wrap(x, width = 14), "\n(n = ", as.integer(group_counts[x]), ")")
      }
    ) +
    scale_y_continuous(labels = scales::percent) +
    scale_fill_manual(values = vote_colors) +
    labs(
      title = title,
      x = xlab,
      y = "Share of Respondents",
      fill = "Presidential Vote"
    ) +
    theme_minimal()
}


# summarize_vote_by()
# Table with the number of respondents in each category of a variable and the
# percent of them who voted Democrat and Republican for president.
# Inputs:
#   data - data frame with a `vote_pres` column (e.g. anes_cleaned)
#   var  - name of the categorical variable, as a string
# Output: a data frame with columns <var>, n, pct_democrat, pct_republican
summarize_vote_by <- function(data, var) {
  data %>%
    filter(!is.na(.data[[var]])) %>%
    group_by(across(all_of(var))) %>%
    summarise(
      n = n(),
      pct_democrat = round(100 * mean(vote_pres == "Democrat"), 1),
      pct_republican = round(100 * mean(vote_pres == "Republican"), 1),
      .groups = "drop"
    )
}


# test_vote_association()
# Chi-square test of independence between one categorical variable and the
# presidential vote. Respondents with a missing value of the variable are
# left out, as in the tests at the top of 13_Analysis.Rmd.
# Inputs:
#   data - data frame with a `vote_pres` column (e.g. anes_cleaned)
#   var  - name of the categorical variable, as a string
# Output: the result of chisq.test() (an "htest" object)
test_vote_association <- function(data, var) {
  test_data <- data %>% filter(!is.na(.data[[var]]))
  chisq.test(table(test_data[[var]], test_data$vote_pres))
}


# plot_vote_heatmap()
# Heat map of the percent who voted Democratic for every combination of two
# categorical variables. Blue cells are majority Democratic, red cells are
# majority Republican and the color is white at 50%. Each cell is labeled with
# the percent and the number of respondents; cells with fewer than `min_n`
# respondents are left gray and unlabeled because their percent is unreliable.
# Inputs:
#   data  - data frame with a `vote_pres` column (e.g. anes_processed)
#   var_x, var_y - names of the two categorical variables, as strings
#   title, xlab, ylab - plot title and axis labels
#   min_n - smallest cell size that is shown (default 20)
# Output: a ggplot object
plot_vote_heatmap <- function(data, var_x, var_y, title, xlab, ylab, min_n = 20) {
  cells <- data %>%
    filter(!is.na(.data[[var_x]]), !is.na(.data[[var_y]])) %>%
    group_by(x = .data[[var_x]], y = .data[[var_y]]) %>%
    summarise(n = n(), pct_dem = mean(vote_pres == "Democrat"), .groups = "drop") %>%
    mutate(pct_shown = ifelse(n >= min_n, pct_dem, NA),
           label = ifelse(n >= min_n,
                          paste0(round(100 * pct_dem), "%\n(n = ", n, ")"),
                          paste0("n = ", n)))
  
  ggplot(cells, aes(x = x, y = y, fill = pct_shown)) +
    geom_tile(color = "white", linewidth = 1) +
    geom_text(aes(label = label), size = 2.8, color = "grey10") +
    scale_fill_gradient2(low = vote_colors[["Republican"]], mid = "#f7f7f7",
                         high = vote_colors[["Democrat"]], midpoint = 0.5,
                         limits = c(0, 1), labels = scales::percent,
                         na.value = "grey90", name = "Voted\nDemocratic") +
    scale_x_discrete(labels = function(x) stringr::str_wrap(x, width = 12)) +
    labs(title = title, x = xlab, y = ylab,
         caption = paste0("Gray cells have fewer than ", min_n,
                          " respondents and are not colored.")) +
    theme_minimal() +
    theme(panel.grid = element_blank())
}


# plot_vote_share_grid()
# Horizontal stacked 100% bar charts in one figure, one panel per categorical
# variable, so the vote share across the categories of every characteristic
# can be compared at a glance (and the report stays short). The number of
# respondents in each category is printed after its label.
# Inputs:
#   data  - data frame with a `vote_pres` column (e.g. anes_processed)
#   vars  - named character vector: names are panel titles, values are
#           column names (e.g. c("Race / ethnicity" = "race"))
#   title - plot title
#   ncol  - number of panel columns (default 2)
# Output: a ggplot object
plot_vote_share_grid <- function(data, vars, title, ncol = 2) {
  plot_data <- map_dfr(names(vars), function(panel) {
    v <- vars[[panel]]
    d <- data %>% filter(!is.na(.data[[v]]))
    values <- factor(d[[v]])
    counts <- table(values)
    data.frame(panel = panel, vote_pres = d$vote_pres,
               category = paste0(as.character(values), " (n = ",
                                 as.integer(counts[as.character(values)]), ")"),
               order = as.integer(values))
  }) %>%
    mutate(panel = factor(panel, levels = names(vars)),
           # first category at the top of each panel
           category = reorder(category, -(order + 100 * as.integer(panel))))
  
  ggplot(plot_data, aes(x = category, fill = vote_pres)) +
    geom_bar(position = position_fill(reverse = TRUE), width = 0.75) +
    geom_hline(yintercept = 0.5, linetype = "dashed", color = "grey30", linewidth = 0.3) +
    coord_flip() +
    facet_wrap(~ panel, scales = "free_y", ncol = ncol) +
    scale_y_continuous(labels = scales::percent, breaks = c(0, 0.25, 0.5, 0.75, 1)) +
    scale_fill_manual(values = vote_colors) +
    labs(title = title, x = NULL, y = "Share of respondents", fill = "Presidential vote") +
    theme_minimal(base_size = 9) +
    theme(legend.position = "bottom", panel.grid.major.y = element_blank(),
          strip.text = element_text(face = "bold", hjust = 0))
}
