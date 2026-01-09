/**************************************************************************
 * LASSO REGRESSION MODEL - AIRBNB AUSTIN PRICING ANALYSIS
 * 
 * WHAT THIS DOES (IN PLAIN ENGLISH):
 * 
 * 1. LASSO picks the best predictors automatically (no manual selection needed)
 * 2. Checks if model assumptions are met (residuals should be random, normal)
 * 3. Calculates R² (how much variance explained) and RMSE (prediction error)
 * 4. Compares Train vs Test performance (similar = no overfitting!)
 * 
 * HOW LASSO WORKS:
 * - Starts with ALL 38 possible predictors
 * - Gradually adds variables one-by-one based on importance
 * - Shrinks weak predictors to zero (automatic feature selection)
 * - Stops when SBC says "adding more doesn't help"
 * - Result: Only keeps predictors that actually matter
 * 
 * WHAT TO LOOK FOR:
 * ✓ Residual plots: Random scatter (no patterns) = assumptions met
 * ✓ Q-Q plot: Points on diagonal line = normality satisfied  
 * ✓ Train RMSE ≈ Test RMSE = No overfitting (good!)
 * ✓ High R² (>0.60) = Model explains most of the variance
 **************************************************************************/

/**************************************************************************
 * STEP 1: DEFINE PREDICTOR VARIABLES
 **************************************************************************/

/* Numeric predictors (standardized) */
%let numvar =
    accommodates
    availability_30 availability_60 availability_90 availability_365 availability_eoy
    beds_per_accom bath_per_accom
    estimated_occupancy_l365d estimated_revenue_l365d
    minimum_nights maximum_nights;

/* Categorical predictors */
%let catvar =
    beds_cat bedrooms_cat bathrooms_cat
    Property_CAT Room_CAT
    region3
    instant_bookable
    host_is_superhost host_has_profile_pic host_identity_verified;


/**************************************************************************
 * STEP 2: FIT LASSO REGRESSION MODEL
 **************************************************************************/

title "LASSO Regression Model - Log(Price) Prediction";
title2 "Variable Selection using SBC Criterion";

ODS GRAPHICS ON;

proc glmselect data=WORK.train
               outdesign(addinputvars)=Work.reg_design_log
               plots(stepaxis=normb)=all;
    class &catvar.;
    model price_log = &numvar. &catvar.
          / selection=lasso(choose=SBC stop=none) 
            stats=all;
    output out=train_score_log predicted=p_price_log residual=r_price_log;
    score data=WORK.test predicted residual out=test_score_log;
run;

title;


/**************************************************************************
 * STEP 3: EXAMINE REGRESSION ASSUMPTIONS
 * - Residual plots (linearity, homoscedasticity)
 * - Normality of residuals
 * - Distribution of residuals
 **************************************************************************/

title "Regression Diagnostics - Training Set";
title2 "Examining Model Assumptions";

/* Visual diagnostics using the scored training data */
/* First, calculate the standard deviation of residuals */
proc sql noprint;
    select std(r_price_log) into :res_std
    from train_score_log;
quit;

/* Create diagnostics dataset with standardized residuals */
data diagnostics;
    set train_score_log;
    /* Standardized residuals */
    std_residual = r_price_log / &res_std;
run;

/* 1. Residual Plot - Check for Linearity and Homoscedasticity */
proc sgplot data=diagnostics;
    scatter x=p_price_log y=r_price_log / transparency=0.3 markerattrs=(color=steelblue);
    refline 0 / axis=y lineattrs=(color=red pattern=dash);
    xaxis label="Predicted Log(Price)";
    yaxis label="Residuals";
    title3 "Residual Plot - Check for Patterns";
run;

/* 2. Q-Q Plot - Check for Normality of Residuals */
proc univariate data=diagnostics normal;
    var r_price_log;
    histogram r_price_log / normal;
    qqplot r_price_log / normal(mu=est sigma=est);
    title3 "Normality Check - Q-Q Plot and Histogram";
run;

/* 3. Residual Distribution Statistics */
proc means data=diagnostics n mean std min max q1 median q3;
    var r_price_log;
    title3 "Residual Distribution Statistics";
run;

/* 4. Fitted vs Actual Plot */
proc sgplot data=diagnostics;
    scatter x=price_log y=p_price_log / transparency=0.3 markerattrs=(color=steelblue);
    lineparm x=0 y=0 slope=1 / lineattrs=(color=red pattern=dash) 
             legendlabel="Perfect Prediction";
    xaxis label="Actual Log(Price)";
    yaxis label="Predicted Log(Price)";
    title3 "Predicted vs Actual - Model Fit";
run;

title;


/**************************************************************************
 * STEP 4A: CALCULATE PERFORMANCE METRICS - TRAINING SET
 * Metrics: R², RMSE (on log scale and original price scale)
 **************************************************************************/

title "Model Performance - Training Set (Goodness of Fit)";

data train_eval;
    set train_score_log;
    /* Calculate errors on log scale */
    residual_error = price_log - p_price_log;
    squared_error = residual_error ** 2;
    
    /* Transform back to original price scale for interpretability */
    actual_price = exp(price_log);
    predicted_price = exp(p_price_log);
    price_error = actual_price - predicted_price;
    price_error_sq = price_error ** 2;
    
    keep price_log p_price_log residual_error squared_error 
         actual_price predicted_price price_error price_error_sq;
run;

/* Calculate summary statistics */
proc means data=train_eval n mean std min max;
    var residual_error squared_error price_error;
    title3 "Error Distribution Summary";
run;

/* Calculate RMSE and R² - Simple approach */
proc means data=train_eval noprint;
    var price_log squared_error actual_price price_error_sq price_error;
    output out=train_stats
           n=N
           mean(price_log)=Mean_Log_Price
           std(price_log)=SD_Log_Price  
           mean(squared_error)=MSE_Log
           sum(squared_error)=SSE_Log
           var(price_log)=Var_Log_Price
           mean(actual_price)=Mean_Price
           mean(price_error_sq)=MSE_Price
           mean(price_error)=MAE_Price;
run;

data train_metrics;
    set train_stats;
    
    /* Calculate RMSE and R-Square */
    RMSE_Log = sqrt(MSE_Log);
    SST_Log = Var_Log_Price * (N-1);  /* Total sum of squares */
    R_Squared_Log = 1 - (SSE_Log / SST_Log);
    RMSE_Price = sqrt(MSE_Price);
    
    format Mean_Price RMSE_Price MAE_Price dollar10.2;
    format RMSE_Log R_Squared_Log 8.4;
    
    keep N Mean_Log_Price RMSE_Log R_Squared_Log Mean_Price RMSE_Price MAE_Price;
    
    label N = "Observations"
          Mean_Log_Price = "Mean Log(Price)"
          RMSE_Log = "RMSE (log scale)"
          R_Squared_Log = "R-Square"
          Mean_Price = "Mean Price ($)"
          RMSE_Price = "RMSE ($)"
          MAE_Price = "MAE ($)";
run;

proc print data=train_metrics noobs label;
    title3 "Training Set Performance Metrics";
run;

title;


/**************************************************************************
 * STEP 4B: CALCULATE PERFORMANCE METRICS - TEST SET
 * Metrics: R², RMSE (on log scale and original price scale)
 **************************************************************************/

title "Model Performance - Test Set (Predictive Accuracy)";

data test_eval;
    set test_score_log;
    /* Calculate errors on log scale */
    residual_error = price_log - p_price_log;
    squared_error = residual_error ** 2;
    
    /* Transform back to original price scale */
    actual_price = exp(price_log);
    predicted_price = exp(p_price_log);
    price_error = actual_price - predicted_price;
    price_error_sq = price_error ** 2;
    
    keep price_log p_price_log residual_error squared_error 
         actual_price predicted_price price_error price_error_sq;
run;

/* Calculate summary statistics */
proc means data=test_eval n mean std min max;
    var residual_error squared_error price_error;
    title3 "Error Distribution Summary";
run;

/* Calculate RMSE and R² - Simple approach */
proc means data=test_eval noprint;
    var price_log squared_error actual_price price_error_sq price_error;
    output out=test_stats
           n=N
           mean(price_log)=Mean_Log_Price
           std(price_log)=SD_Log_Price  
           mean(squared_error)=MSE_Log
           sum(squared_error)=SSE_Log
           var(price_log)=Var_Log_Price
           mean(actual_price)=Mean_Price
           mean(price_error_sq)=MSE_Price
           mean(price_error)=MAE_Price;
run;

data test_metrics;
    set test_stats;
    
    /* Calculate RMSE and R-Square */
    RMSE_Log = sqrt(MSE_Log);
    SST_Log = Var_Log_Price * (N-1);  /* Total sum of squares */
    R_Squared_Log = 1 - (SSE_Log / SST_Log);
    RMSE_Price = sqrt(MSE_Price);
    
    format Mean_Price RMSE_Price MAE_Price dollar10.2;
    format RMSE_Log R_Squared_Log 8.4;
    
    keep N Mean_Log_Price RMSE_Log R_Squared_Log Mean_Price RMSE_Price MAE_Price;
    
    label N = "Observations"
          Mean_Log_Price = "Mean Log(Price)"
          RMSE_Log = "RMSE (log scale)"
          R_Squared_Log = "R-Square"
          Mean_Price = "Mean Price ($)"
          RMSE_Price = "RMSE ($)"
          MAE_Price = "MAE ($)";
run;

proc print data=test_metrics noobs label;
    title3 "Test Set Performance Metrics";
run;

title;


/**************************************************************************
 * STEP 4C: COMPARE TRAINING VS TEST PERFORMANCE
 **************************************************************************/

title "Model Comparison: Training vs Test Performance";

data performance_comparison;
    set train_metrics (in=a) test_metrics (in=b);
    length Dataset $10;
    if a then Dataset = "Training";
    if b then Dataset = "Test";
run;

proc print data=performance_comparison noobs label;
    var Dataset N RMSE_Log R_Squared_Log RMSE_Price MAE_Price;
    title2 "Key Performance Indicators";
    title3 "Training vs Test: Look for similar RMSE = No Overfitting";
run;

title;


/**************************************************************************
 * STEP 5: VARIABLE SELECTION SUMMARY
 * Document which predictors LASSO retained vs. omitted
 **************************************************************************/

title "LASSO Variable Selection Summary";
title2 "Predictors Retained by the Model";

/* Extract parameter estimates to see which variables were selected */
ods output ParameterEstimates=selected_vars;
proc glmselect data=WORK.train;
    class &catvar.;
    model price_log = &numvar. &catvar.
          / selection=lasso(choose=SBC stop=none);
run;

/* Identify retained vs omitted variables */
data variable_selection;
    set selected_vars;
    where Parameter ne 'Intercept';
    
    length Selection_Status $10;
    if Estimate ne 0 then Selection_Status = "Retained";
    else Selection_Status = "Omitted";
    
    keep Parameter Estimate Selection_Status;
run;

/* Summary of variable selection */
proc freq data=variable_selection;
    tables Selection_Status / nocum;
    title3 "Count of Retained vs Omitted Predictors";
run;

/* List retained variables with coefficients */
proc print data=variable_selection noobs;
    where Selection_Status = "Retained";
    var Parameter Estimate;
    title3 "Retained Predictors and Their Coefficients";
    format Estimate 8.4;
run;

/* List omitted variables */
proc print data=variable_selection noobs;
    where Selection_Status = "Omitted";
    var Parameter;
    title3 "Omitted Predictors (Coefficient = 0)";
run;

title;

ODS GRAPHICS OFF;


/**************************************************************************
 * SUMMARY STATISTICS TO CONSOLE
 **************************************************************************/

/* Print key findings to log */
%put ========================================;
%put LASSO REGRESSION MODEL - SUMMARY;
%put ========================================;
%put Model: price_log = f(accommodates, availability, amenities, property features);
%put Selection Method: LASSO with SBC criterion;
%put ========================================;
%put Review the output tables above for:;
%put   - Regression diagnostics (residual plots, VIF);
%put   - Training performance (R², RMSE);
%put   - Test performance (R², RMSE);
%put   - Selected vs omitted variables;
%put ========================================;
