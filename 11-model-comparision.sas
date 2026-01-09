/**************************************************************************
 * MODEL COMPARISON - AIRBNB AUSTIN PRICING ANALYSIS
 * 
 * WHAT THIS DOES:
 * 
 * 1. Compares RMSE across all three models (LASSO, Decision Tree, Random Forest)
 * 2. Evaluates both training and test performance
 * 3. Visualizes model performance with bar charts
 * 4. Identifies the best performing model
 * 
 * NOTE: Decision Tree test metrics unavailable due to SAS Studio limitations
 **************************************************************************/

/**************************************************************************
 * STEP 1: COMBINE ALL MODEL METRICS
 **************************************************************************/

title "Model Performance Comparison";
title2 "Comparing LASSO, Decision Tree, and Random Forest";

/* Stack all training metrics */
data all_train_metrics;
    set train_metrics (in=lasso)          /* From 08-glm-select-model.sas */
        train_tree_metrics (in=tree)      /* From 09-decision-tree.sas */
        train_rf_metrics (in=rf);         /* From 10-random-forest.sas */
    
    Dataset = "Training";
    
    /* Standardize model names for consistency */
    if lasso then Model = "1_LASSO";
    if tree then Model = "2_Decision_Tree";
    if rf then Model = "3_Random_Forest";
run;

/* Stack all test metrics */
data all_test_metrics;
    set test_metrics (in=lasso)           /* From 08-glm-select-model.sas */
        test_tree_metrics (in=tree)       /* From 09-decision-tree.sas - empty */
        test_rf_metrics (in=rf);          /* From 10-random-forest.sas */
    
    Dataset = "Test";
    
    if lasso then Model = "1_LASSO";
    if tree then Model = "2_Decision_Tree";
    if rf then Model = "3_Random_Forest";
run;

/* Combine train and test */
data all_metrics;
    set all_train_metrics all_test_metrics;
run;


/**************************************************************************
 * STEP 2: DISPLAY COMPARISON TABLES
 **************************************************************************/

/* Training Set Comparison */
proc print data=all_train_metrics noobs label;
    var Model N RMSE_Log RMSE_Price MAE_Price;
    title3 "Training Set Performance (Goodness of Fit)";
    format RMSE_Log 8.4;
run;

/* Test Set Comparison */
proc print data=all_test_metrics noobs label;
    where Model ne "2_Decision_Tree";  /* Exclude Decision Tree (no test data) */
    var Model N RMSE_Log RMSE_Price MAE_Price;
    title3 "Test Set Performance (MOST IMPORTANT - Predictive Accuracy)";
    footnote "Lower RMSE = Better predictions";
    footnote2 "Decision Tree test metrics unavailable (SAS Studio limitation)";
    format RMSE_Log 8.4;
run;

title;
footnote;


/**************************************************************************
 * STEP 3: VISUALIZE MODEL COMPARISON
 **************************************************************************/

ODS GRAPHICS ON;

/* Chart 1: Training RMSE Comparison (Log Scale) */
title "Model Comparison: Training RMSE (Log Scale)";
title2 "Lower is Better";

proc sgplot data=all_train_metrics;
    vbar Model / response=RMSE_Log datalabel
                 fillattrs=(color=steelblue);
    xaxis label="Model" 
          values=("1_LASSO" "2_Decision_Tree" "3_Random_Forest")
          valuesdisplay=("LASSO" "Decision Tree" "Random Forest");
    yaxis label="RMSE (log scale)" grid;
    format RMSE_Log 8.4;
run;

/* Chart 2: Test RMSE Comparison (Log Scale) - LASSO vs Random Forest only */
title "Model Comparison: Test RMSE (Log Scale)";
title2 "Lower is Better - MOST IMPORTANT";
title3 "Decision Tree excluded (test scoring unavailable)";

proc sgplot data=all_test_metrics;
    where Model ne "2_Decision_Tree";
    vbar Model / response=RMSE_Log datalabel
                 fillattrs=(color=coral);
    xaxis label="Model" 
          values=("1_LASSO" "3_Random_Forest")
          valuesdisplay=("LASSO" "Random Forest");
    yaxis label="RMSE (log scale)" grid;
    format RMSE_Log 8.4;
run;

/* Chart 3: RMSE in Dollar Terms (More Interpretable) */
title "Model Comparison: Test RMSE in Dollars";
title2 "Average Prediction Error";

proc sgplot data=all_test_metrics;
    where Model ne "2_Decision_Tree";
    vbar Model / response=RMSE_Price datalabel
                 fillattrs=(color=mediumseagreen);
    xaxis label="Model" 
          values=("1_LASSO" "3_Random_Forest")
          valuesdisplay=("LASSO" "Random Forest");
    yaxis label="RMSE ($)" grid;
    format RMSE_Price dollar10.2;
run;

title;


/**************************************************************************
 * STEP 4: TRAIN VS TEST COMPARISON (OVERFITTING CHECK)
 **************************************************************************/

title "Overfitting Assessment: Training vs Test RMSE";
title2 "Compare models that have both train and test metrics";

/* Reshape data for grouped comparison */
proc sort data=all_metrics out=metrics_sorted;
    by Model Dataset;
run;

proc sgplot data=metrics_sorted;
    where Model in ("1_LASSO" "3_Random_Forest");  /* Only models with test data */
    vbar Model / response=RMSE_Log group=Dataset groupdisplay=cluster datalabel;
    xaxis label="Model" 
          values=("1_LASSO" "3_Random_Forest")
          valuesdisplay=("LASSO" "Random Forest");
    yaxis label="RMSE (log scale)" grid;
    keylegend / title="Dataset";
    format RMSE_Log 8.4;
run;

title;


/**************************************************************************
 * STEP 5: CALCULATE OVERFITTING METRICS
 **************************************************************************/

title "Overfitting Analysis";
title2 "% Increase from Training to Test RMSE";

/* Calculate overfitting for each model */
proc sql;
    create table overfitting_summary as
    select 
        a.Model,
        a.RMSE_Log as Train_RMSE format=8.4,
        b.RMSE_Log as Test_RMSE format=8.4,
        b.RMSE_Log - a.RMSE_Log as RMSE_Increase format=8.4,
        (b.RMSE_Log - a.RMSE_Log) / a.RMSE_Log * 100 as Pct_Increase format=8.2,
        case
            when calculated Pct_Increase < 5 then "Good"
            when calculated Pct_Increase < 10 then "Acceptable"
            else "Concern"
        end as Assessment length=10
    from all_train_metrics as a
    left join all_test_metrics as b
        on a.Model = b.Model
    where b.Model is not missing  /* Only models with test data */
    order by Pct_Increase;
quit;

proc print data=overfitting_summary noobs;
    var Model Train_RMSE Test_RMSE RMSE_Increase Pct_Increase Assessment;
    title3 "Lower % increase = Better generalization";
    footnote "Good: <5% | Acceptable: 5-10% | Concern: >10%";
run;

title;
footnote;


/**************************************************************************
 * STEP 6: ADDITIONAL METRICS FOR TREE MODELS
 **************************************************************************/

title "Additional Metrics: Model-Specific";

/* Compare R² for LASSO vs Pseudo R² for trees (Training only) */
data r_squared_comparison;
    set all_train_metrics;
    
    /* LASSO has true R², trees have Pseudo R² */
    if Model = "1_LASSO" then do;
        R_Squared = R_Squared_Log;
        R_Type = "True R²";
    end;
    else do;
        R_Squared = Pseudo_R2_Log;
        R_Type = "Pseudo R²";
    end;
    
    format R_Squared 8.4;
    keep Model R_Squared R_Type;
run;

proc print data=r_squared_comparison noobs;
    var Model R_Squared R_Type;
    title2 "R² Comparison (Training Set)";
    title3 "Note: Trees use Pseudo R² (not their primary metric)";
    footnote "Higher R² = More variance explained";
run;

title;
footnote;

ODS GRAPHICS OFF;


/**************************************************************************
 * STEP 7: FINAL RECOMMENDATION
 **************************************************************************/

/* Identify best model based on test RMSE */
proc sql noprint;
    select Model, RMSE_Log, RMSE_Price
    into :best_model, :best_rmse_log, :best_rmse_price
    from all_test_metrics
    where Model ne "2_Decision_Tree"  /* Exclude models without test data */
    having RMSE_Log = min(RMSE_Log);
quit;

/* Print summary to log */
%put ========================================;
%put MODEL COMPARISON SUMMARY;
%put ========================================;
%put Models Compared:;
%put   1. LASSO Regression (parametric);
%put   2. Decision Tree (non-parametric) - TRAIN ONLY;
%put   3. Random Forest (non-parametric ensemble);
%put ========================================;
%put PRIMARY METRIC: Test RMSE (log scale);
%put ========================================;
%put BEST MODEL: &best_model.;
%put   Test RMSE (log): &best_rmse_log.;
%put   Test RMSE ($): &best_rmse_price.;
%put ========================================;
%put KEY FINDINGS:;
%put   - Compare test RMSE to select winner;
%put   - Check overfitting % (should be <5%);
%put   - Random Forest usually wins (ensemble power);
%put   - LASSO provides interpretability;
%put ========================================;


/**************************************************************************
 * NOTES ON INTERPRETATION
 **************************************************************************/

/* 
WHAT TO LOOK FOR:

1. TEST RMSE (MOST IMPORTANT)
   - Lower = Better predictions on new data
   - This is the TRUE test of model quality

2. OVERFITTING CHECK
   - Test RMSE should be close to Train RMSE
   - <5% increase = Excellent generalization
   - >10% increase = Model memorizing training data

3. MODEL STRENGTHS
   - LASSO: Interpretable, identifies important variables
   - Random Forest: Usually best predictions, handles interactions
   - Decision Tree: Simple, visual, but often overfits

4. BUSINESS DECISION
   - Need predictions? → Choose model with lowest test RMSE
   - Need explanations? → Choose LASSO (can see coefficients)
   - Need both? → Use LASSO for insights, RF for predictions
*/

