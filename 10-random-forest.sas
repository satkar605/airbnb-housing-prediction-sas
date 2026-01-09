/**************************************************************************
 * RANDOM FOREST MODEL - AIRBNB AUSTIN PRICING ANALYSIS
 **************************************************************************/

/* Numeric predictors (raw, not standardized) */
%let numvar_tree =
    accommodates
    beds bedrooms bathrooms
    availability_30 availability_60 availability_90 availability_365
    estimated_occupancy_l365d estimated_revenue_l365d
    minimum_nights maximum_nights;

/* Categorical predictors (original, not collapsed) */
%let catvar_tree =
    property_type room_type
    neighbourhood_cleansed
    instant_bookable
    host_is_superhost host_has_profile_pic host_identity_verified;


/**************************************************************************
 * BUILD RANDOM FOREST MODEL
 **************************************************************************/

title "Random Forest Model - Log(Price) Prediction";

ODS GRAPHICS ON;

proc hpforest data=WORK.train
              seed=42
              maxtrees=300
              vars_to_try=7
              maxdepth=20
              leafsize=6
              alpha=0.1
              trainfraction=0.6;
    
    target price_log / level=interval;
    input &numvar_tree. / level=interval;
    input &catvar_tree. / level=nominal;
    
    ods output fitstatistics=rf_fit_stats;
run;

ODS GRAPHICS OFF;


/**************************************************************************
 * GET FINAL ROW AND TRANSPOSE TO SEE ALL VARIABLES
 **************************************************************************/

data rf_final;
    set rf_fit_stats end=last;
    if last;
run;

/* Transpose to see variable names and values */
proc transpose data=rf_final out=rf_transposed name=Variable;
run;

proc print data=rf_transposed;
    title "All Variables and Their Values (Final Model - 300 Trees)";
run;


/**************************************************************************
 * CREATE PERFORMANCE TABLE WITH CORRECT VARIABLE NAMES
 **************************************************************************/

title "Random Forest: Training vs OOB Performance";
title2 "Key Performance Indicators";

data rf_performance;
    set rf_final;
    length Dataset $12;
    
    /* Training metrics - PredAll is training ASE */
    Dataset = "Training";
    ASE_Log = PredAll;
    RMSE_Log = sqrt(PredAll);
    output;
    
    /* OOB metrics - PredOob is OOB ASE */
    Dataset = "OOB";
    ASE_Log = PredOob;
    RMSE_Log = sqrt(PredOob);
    output;
    
    format RMSE_Log ASE_Log 8.4;
    keep Dataset RMSE_Log ASE_Log;
run;

proc print data=rf_performance noobs label;
    var Dataset RMSE_Log ASE_Log;
    label Dataset = "Dataset"
          RMSE_Log = "RMSE (log scale)"
          ASE_Log = "ASE (log scale)";
    footnote "OOB = Out-of-Bag validation (built-in test performance)";
run;

title;
footnote;


/**************************************************************************
 * CREATE METRICS FOR MODEL COMPARISON
 **************************************************************************/

data train_rf_metrics;
    set rf_final;
    length Model $20;
    Model = "Random Forest";
    N = .;
    RMSE_Log = sqrt(PredAll);
    ASE_Log = PredAll;
    Pseudo_R2_Log = .;
    Mean_Log_Price = .;
    Mean_Price = .;
    RMSE_Price = .;
    MAE_Price = .;
    format RMSE_Log ASE_Log 8.4;
    keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
run;

data test_rf_metrics;
    set rf_final;
    length Model $20;
    Model = "Random Forest";
    N = .;
    RMSE_Log = sqrt(PredOob);
    ASE_Log = PredOob;
    Pseudo_R2_Log = .;
    Mean_Log_Price = .;
    Mean_Price = .;
    RMSE_Price = .;
    MAE_Price = .;
    format RMSE_Log ASE_Log 8.4;
    keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
run;
