# STAT107Final
STAT 107 Final Project

Who Voted for Whom in 2024? Demographics, Social Class and Party Identification in U.S. Presidential Vote Choice
We pulled from the 2024 American National Election Studies (ANES) to ask which characteristics are associated with voting either Democrat or Republican for th the 2024 presidential election. We cleaned the data and kept the 3,603 respondents who reported voting for either R or D and studied their characteristics (ex: age, gender, ethnicity, education level, party identification, etc). Visualizations and tests show that vote choice significantly differs across every characteristic, with party ID being the strongest relationship and age the weakest. Leaving party ID out, we then predicted vote choice from demographics with a logistic regression and a random forest. Both models were correct for about 63-64% of test respondents (vs. a 57% baseline), the difference between them was not statistically significant, and both found race and education to be the strongest demographic determinants of vote choice, followed by gender and social class, with almost no effect of age. 

# Files Used

00_requirements.R is the R document with all of the libraries and packages needed for the code to run. 

01_funct_Plots.R is the base functions for the visualization and the tests of the vote analysis.

02_funct_Models.R is the helper functions for the models: the shared train/test split, cross-validation, accuracy metrics and the model plots.

11_DataCleaning.Rmd is all the data cleaning we did on the initial dataset 

12_cleanedElectionData.RData is our cleaned data. 

13_Analysis.Rmd is our analysis on the data, which has some visualizations 

21_DataProcessing is more data processing and produces 22_processedElection Data. Then 31_DataVisulization.Rmd uses 22_processedElection Data to create visualizations (including heat maps of two characteristics at a time and the presidential vs. House vote). These 3 are split from 13_analysis Rmd. 

40_LogisticRegressionModel.RMD fits the logistic regression on the demographic predictors (no party ID), evaluates it on the training and test data, and saves 41_logisticModel.RData.

42_RandomForestModel.Rmd fits the random forest on the same predictors and the same train/test split, and saves 43_randomForestModel.RData.

50_ModelComparison.Rmd compares the two models (accuracy, ROC/AUC, confusion matrices, significance tests and cross-validation) and saves 51_modelComparison.RData.

FinalReport.Rmd is our final report. 

Stat107Final.RProj is just the internal code that saves our environment. 

anes.csv is our dataset of election data 

# Reproducibility 

First run the libraries and functions in 00, 01 and 02. Then, run 11_DataClearning.Rmd for the initial data cleaning. Then once that is done, that will load into 12_Cleaned Election Data. Then From there, we analyzed the data in 13_Analysis.Rmd (and then later split 13 into 21,22, and 31 because that was what the instructions said to do). Then we synthesized and analyzed in FinalReport.Rmd. 

The full order to reproduce everything from anes.csv is:

1. 11_DataCleaning.Rmd (makes 12_cleanedElectionData.RData)
2. 21_DataProcessing.Rmd (makes 22_processedElectionData.RData)
3. 31_DataVisulization.Rmd (plots and tests)
4. 40_LogisticRegressionModel.RMD (makes 41_logisticModel.RData)
5. 42_RandomForestModel.Rmd (makes 43_randomForestModel.RData)
6. 50_ModelComparison.Rmd (makes 51_modelComparison.RData; needs steps 4 and 5)
7. FinalReport.Rmd (needs steps 2, 4, 5 and 6)

All random steps use a fixed seed, so the results are the same every time.
