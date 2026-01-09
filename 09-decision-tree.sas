/**************************************************************************
 * DECISION TREE MODEL - AIRBNB AUSTIN PRICING ANALYSIS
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
 * BUILD DECISION TREE WITH INTERNAL TRAIN/VALID/TEST SPLIT
 **************************************************************************/

title "Decision Tree Model - Log(Price) Prediction";

ODS GRAPHICS ON;

proc hpsplit data=WORK.train seed=42;
    class &catvar_tree.;
    model price_log = &numvar_tree. &catvar_tree.;
    prune costcomplexity;
    partition fraction(test=0.2 validate=0.2 seed=42);
run;

ODS GRAPHICS OFF;


/**************************************************************************
 * CREATE CLEAN PERFORMANCE TABLE WITH RMSE
 **************************************************************************/

title "Decision Tree: Training vs Test Performance";
title2 "Key Performance Indicators";

/* Manually enter values from "Fit Statistics for Selected Tree" table above */
data tree_performance;
    length Dataset $12;
    
    /* Training */
    Dataset = "Training";
    Observations = .;  /* HPSPLIT doesn't report N in fit stats */
    ASE_Log = 0.1130;
    RMSE_Log = sqrt(ASE_Log);
    output;
    
    /* Test */
    Dataset = "Test";
    Observations = .;
    ASE_Log = 0.1888;
    RMSE_Log = sqrt(ASE_Log);
    output;
    
    format RMSE_Log ASE_Log 8.4;
run;

proc print data=tree_performance noobs label;
    var Dataset RMSE_Log ASE_Log;
    label Dataset = "Dataset"
          RMSE_Log = "RMSE (log scale)"
          ASE_Log = "ASE (log scale)";
run;

title;


/**************************************************************************
 * CREATE METRICS FOR MODEL COMPARISON
 **************************************************************************/

/* Training metrics */
data train_tree_metrics;
    length Model $20;
    Model = "Decision Tree";
    N = .;
    RMSE_Log = sqrt(0.1130);
    ASE_Log = 0.1130;
    
    /* Placeholders for consistency with LASSO */
    Pseudo_R2_Log = .;
    Mean_Log_Price = .;
    Mean_Price = .;
    RMSE_Price = .;
    MAE_Price = .;
    
    format RMSE_Log ASE_Log 8.4;
    keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
run;

/* Test metrics */
data test_tree_metrics;
    length Model $20;
    Model = "Decision Tree";
    N = .;
    RMSE_Log = sqrt(0.1888);
    ASE_Log = 0.1888;
    
    /* Placeholders for consistency with LASSO */
    Pseudo_R2_Log = .;
    Mean_Log_Price = .;
    Mean_Price = .;
    RMSE_Price = .;
    MAE_Price = .;
    
    format RMSE_Log ASE_Log 8.4;
    keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
run;
