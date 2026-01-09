/**************************************************************************
 * PREDICTIVE MODELING OF AIRBNB NIGHTLY PRICES IN AUSTIN, TEXAS
 * 
 * Submitted by:  Satkar Karki
 * Date:          November 2, 2025
 * Submitted to:  Dr. Bartlomiej Hanus
 * 
 * PROJECT OVERVIEW:
 * This analysis develops and compares three predictive models for Airbnb
 * nightly prices in Austin, Texas. Models include LASSO regression, 
 * decision tree, and random forest approaches, evaluated on predictive
 * accuracy using RMSE and R² metrics.
 * 
 * DATA SOURCE: Airbnb listings data (listings.xlsx)
 * TARGET VARIABLE: price_log (log-transformed nightly price)
 * 
 * METHODOLOGY:
 * 1. Data Import and Cleaning
 * 2. Exploratory Data Analysis
 * 3. Missing Value Imputation
 * 4. Feature Engineering
 * 5. Model Development (LASSO, Decision Tree, Random Forest)
 * 6. Model Comparison and Evaluation
 **************************************************************************/


/**************************************************************************
 * BLOCK 1: LIBRARY SETUP AND DATA IMPORT
 **************************************************************************/

/* Establish library reference */
libname atx "/home/u64132146/sasuser.v94/keep-atx-weird";

/* Import data */
proc import datafile="/home/u64132146/sasuser.v94/keep-atx-weird/listings.xlsx"
    out=atx.listings
    dbms=xlsx
    replace;
    getnames=yes;
run;

/* Convert latitude to numeric format */
data atx.listings;
    set atx.listings(rename=(latitude=latitude_char));
    latitude = input(latitude_char, comma15.5);
    drop latitude_char;
    format latitude comma15.5;
run;

/* Verify data structure */
proc contents data=atx.listings; run;
proc means data=atx.listings n nmiss; var latitude; run;


/**************************************************************************
 * BLOCK 2: TARGET VARIABLE EXPLORATION AND TRANSFORMATION
 **************************************************************************/

/* Examine distribution of price */
proc univariate data=atx.listings; 
    var price;
    histogram;
    title "Distribution of Nightly Price (Raw)";
run;

/* Remove outliers and create log-transformed target */
data atx.listings_clean;
    set atx.listings;
    where 29 le price le 2384;
    price_log = log(price);
run;

/* Verify transformation */
proc univariate data=atx.listings_clean;
    var price price_log;
    histogram;
    title "Distribution After Outlier Removal and Log Transformation";
run;


/**************************************************************************
 * BLOCK 3: EXPLORATORY DATA ANALYSIS
 **************************************************************************/

/* Define categorical variables macro */
%let catvar = property_type room_type neighbourhood_cleansed 
              instant_bookable host_is_superhost 
              host_has_profile_pic host_identity_verified;

/* Numeric variable summary */
proc means data=atx.listings_clean n nmiss min max mean median std;
    var _numeric_;
    title "Numeric Variable Summary Statistics";
run;

/* Categorical variable frequencies */
proc freq data=atx.listings_clean;
    tables &catvar. / nocum nopercent;
    title "Categorical Variable Frequency Distributions";
run;


/**************************************************************************
 * BLOCK 4: MISSING VALUE ANALYSIS AND IMPUTATION
 **************************************************************************/

/* Check missing values in key amenity variables */
proc means data=atx.listings_clean n nmiss;
    var beds bedrooms bathrooms;
    title "Missing Value Assessment - Amenity Variables";
run;

/* Analyze relationship between accommodates and amenities */
proc means data=atx.listings_clean;
    class accommodates;
    var beds bedrooms bathrooms;
    output out=accom_stats mean=mean_beds mean_bedrooms mean_bathrooms;
    title "Mean Amenities by Accommodation Capacity";
run;

/* Visualize relationships */
%macro plot_amenity(yvar, ylabel);
    proc sgplot data=atx.listings_clean;
        scatter x=accommodates y=&yvar / jitter transparency=0.3;
        reg x=accommodates y=&yvar / lineattrs=(thickness=2);
        xaxis label="Accommodates" grid;
        yaxis label="&ylabel" grid;
        title "Relationship: Accommodates vs &ylabel";
    run;
%mend;

%plot_amenity(beds, Beds);
%plot_amenity(bedrooms, Bedrooms);
%plot_amenity(bathrooms, Bathrooms);

/* Impute missing amenity values using group means */
proc means data=atx.listings_clean nway;
    class accommodates;
    var beds bedrooms bathrooms;
    output out=accom_means mean=mean_beds mean_bedrooms mean_bathrooms;
run;

proc sort data=atx.listings_clean; by accommodates; run;
proc sort data=accom_means; by accommodates; run;

data atx.listings_imputed;
    merge atx.listings_clean(in=a) accom_means(in=b);
    by accommodates;
    
    if missing(beds) then beds = mean_beds;
    if missing(bedrooms) then bedrooms = mean_bedrooms;
    if missing(bathrooms) then bathrooms = mean_bathrooms;
    
    beds = round(beds, 1);
    bedrooms = round(bedrooms, 1);
    bathrooms = round(bathrooms, 0.5);
    
    drop mean_beds mean_bedrooms mean_bathrooms _TYPE_ _FREQ_;
run;

/* Verify imputation */
proc means data=atx.listings_imputed n nmiss;
    var beds bedrooms bathrooms;
    title "Verification: No Missing Values After Imputation";
run;


/**************************************************************************
 * BLOCK 5: SUPERHOST STATUS ANALYSIS AND IMPUTATION
 **************************************************************************/

/* Assess missing superhost status */
proc freq data=atx.listings_imputed;
    tables host_is_superhost / missing;
    title "Missing Value Assessment - Superhost Status";
run;

/* Test for price difference by superhost status */
proc ttest data=atx.listings_imputed;
    class host_is_superhost;
    var price price_log;
    title "Price Difference by Superhost Status";
run;

/* Impute missing superhost status based on price proximity */
proc means data=atx.listings_imputed nway;
    class host_is_superhost;
    var price_log;
    output out=price_ref mean=mean_price_log;
run;

proc sql;
    select mean_price_log into :mean_log_false from price_ref where host_is_superhost='f';
    select mean_price_log into :mean_log_true from price_ref where host_is_superhost='t';
quit;

data atx.listings_imputed2;
    set atx.listings_imputed;
    
    if missing(host_is_superhost) then do;
        if abs(price_log - &mean_log_true) < abs(price_log - &mean_log_false) then 
            host_is_superhost = 't';
        else 
            host_is_superhost = 'f';
    end;
run;

/* Verify imputation */
proc freq data=atx.listings_imputed2;
    tables host_is_superhost / missing;
    title "Verification: Superhost Status Imputation Complete";
run;


/**************************************************************************
 * BLOCK 6: DATA TRANSFORMATION AND FEATURE ENGINEERING
 **************************************************************************/

/* Data transformation macro - creates engineered features */
%macro clean_data(input=, output=);
    data &output.;
        set &input.;
        
        /* Host listings cleanup */
        if host_listings_count = . then host_listings_count = 1;
        if host_listings_count le 1 then host_count_cat = 'Level 1';
        else if host_listings_count le 10 then host_count_cat = 'Level 2';
        else host_count_cat = 'Level 3';
        
        /* Night limits caps */
        if maximum_nights > 1125 then maximum_nights = 1124;
        if minimum_nights > 31 then minimum_nights = 31;
        
        /* Availability cleanup */
        if availability_30 = . then availability_30 = 0;
        if availability_60 = . then availability_60 = 0;
        if availability_90 = . then availability_90 = 0;
        if availability_365 = . then availability_365 = 0;
        
        /* Calculate end-of-year availability */
        availability_eoy = 365 - availability_365;
        
        /* Ratios (compute BEFORE categorization) */
        if beds not in (., 0) then beds_per_accom = accommodates / beds;
        else beds_per_accom = 0;
        
        if bathrooms not in (., 0) then bath_per_accom = accommodates / bathrooms;
        else bath_per_accom = 0;
        
        /* Categorical buckets */
        length beds_cat $12 bedrooms_cat $12 bathrooms_cat $18;
        
        if 0 <= beds <= 1 then beds_cat = '0–1 Bed';
        else if beds = 2 then beds_cat = '2 Beds';
        else if beds = 3 then beds_cat = '3 Beds';
        else if beds >= 4 then beds_cat = '4+ Beds';
        
        if bedrooms <= 1 then bedrooms_cat = '0–1 Bedroom';
        else if bedrooms = 2 then bedrooms_cat = '2 Bedrooms';
        else if bedrooms = 3 then bedrooms_cat = '3 Bedrooms';
        else if bedrooms >= 4 then bedrooms_cat = '4+ Bedrooms';
        
        if bathrooms <= 1 then bathrooms_cat = 'Single Bathroom';
        else if bathrooms > 1 then bathrooms_cat = 'Multiple Bathrooms';
        
        /* Property type collapsed */
        length Property_CAT $20 Room_CAT $20;
        
        if property_type in (
            'Entire home','Entire rental unit','Entire condo','Entire townhouse',
            'Entire loft','Entire guesthouse','Entire guest suite','Entire cottage',
            'Entire bungalow','Entire cabin','Entire chalet','Entire villa',
            'Entire vacation home'
        ) then Property_CAT = 'Residential';
        else Property_CAT = 'Non-Residential';
        
        /* Room type collapsed */
        if room_type = 'Entire home/apt' then Room_CAT = 'Entire home/apt';
        else Room_CAT = 'Non-entire';
        
        /* Boolean flags */
        if strip(has_availability) = '' then has_availability = 't';
        if strip(host_has_profile_pic) = '' then host_has_profile_pic = 'f';
        if strip(instant_bookable) = '' then instant_bookable = 'f';
        if strip(host_is_superhost) = '' then host_is_superhost = 'f';
        if strip(host_identity_verified) = '' then host_identity_verified = 'f';
        
        /* Geographic collapse: 3 regions */
        length region3 $20;
        select (neighbourhood_cleansed);
            when ('78701','78702','78703','78704','78705','78712')
                region3 = 'Central Core';
            when ('78717','78726','78727','78728','78729','78730','78731','78732','78733',
                  '78734','78735','78736','78737','78738','78739','78746','78750','78759')
                region3 = 'North/West';
            when ('78719','78721','78722','78723','78724','78725','78741','78742','78744',
                  '78745','78747','78748','78749','78751','78752','78753','78754','78756',
                  '78757','78758')
                region3 = 'South/East';
            otherwise region3 = 'Other';
        end;
        
        /* Drop unneeded fields */
        drop id listing_url name description neighborhood_overview amenities picture_url
             host_id host_url host_thumbnail_url host_picture_url host_name host_about
             host_verifications host_location host_neighbourhood
             scrape_id source last_scraped calendar_last_scraped calendar_updated
             host_since first_review last_review
             review_scores_accuracy review_scores_checkin review_scores_cleanliness
             review_scores_communication review_scores_location review_scores_rating
             review_scores_value reviews_per_month number_of_reviews
             number_of_reviews_l30d number_of_reviews_ltm number_of_reviews_ly
             host_listings_count host_total_listings_count calculated_host_listings_count
             calculated_host_listings_count_e calculated_host_listings_count_p
             calculated_host_listings_count_s
             minimum_maximum_nights maximum_minimum_nights minimum_minimum_nights
             maximum_maximum_nights minimum_nights_avg_ntm maximum_nights_avg_ntm
             license latitude longitude neighbourhood_group_cleansed;
    run;
%mend;

/* Apply transformation macro */
%clean_data(input=atx.listings_imputed2, output=atx.listings_final);


/* Verify transformation - Numeric features */
proc means data=atx.listings_final n nmiss min max mean median std;
    var accommodates beds bedrooms bathrooms
        availability_30 availability_60 availability_90 availability_365 availability_eoy
        beds_per_accom bath_per_accom
        estimated_occupancy_l365d estimated_revenue_l365d
        minimum_nights maximum_nights;
    title "Post-Transformation: Numeric Feature Summary";
run;

/* Verify transformation - Categorical features */
proc freq data=atx.listings_final;
    tables beds_cat bedrooms_cat bathrooms_cat
           Property_CAT Room_CAT region3 host_count_cat
           instant_bookable host_is_superhost host_has_profile_pic host_identity_verified
           / nocum nopercent;
    title "Post-Transformation: Categorical Feature Distribution";
run;


/**************************************************************************
 * BLOCK 7: PREDICTOR STANDARDIZATION FOR LINEAR MODELS
 **************************************************************************/

/* Define numeric predictors for linear models */
%let numvar = accommodates
              availability_30 availability_60 availability_90 availability_365 availability_eoy
              beds_per_accom bath_per_accom
              estimated_occupancy_l365d estimated_revenue_l365d
              minimum_nights maximum_nights;

/* Summary of engineered features */
proc means data=atx.listings_final n nmiss min max mean median std;
    var &numvar.;
    title "Engineered Feature Summary Statistics";
run;

/* Standardize numeric predictors for LASSO */
proc stdize data=atx.listings_final
            out=atx.listings_std
            method=std;
    var &numvar.;
run;

/* Verify standardization */
proc means data=atx.listings_std n nmiss min max mean median std;
    var &numvar.;
    title "Verification: Standardized Predictors";
run;


/**************************************************************************
 * BLOCK 8: MULTICOLLINEARITY ASSESSMENT
 **************************************************************************/

/* Correlation matrix */
proc corr data=atx.listings_std nosimple pearson plots=matrix(histogram);
    var &numvar.;
    title "Correlation Matrix - Standardized Predictors";
run;

/* Variance Inflation Factor analysis */
proc reg data=atx.listings_std;
    model price_log = &numvar. / vif tol;
    title "Multicollinearity Assessment - VIF Analysis";
run;
quit;


/**************************************************************************
 * BLOCK 9: TRAIN-TEST SPLIT
 **************************************************************************/

/* Create 80-20 train-test split */
proc surveyselect data=atx.listings_final samprate=0.20 seed=42
    out=atx.full outall method=srs;
run;

data atx.train atx.test;
    set atx.full;
        if selected=0 then output atx.train;
        else output atx.test;
        drop selected;
run;

proc contents data=atx.train; run;


/**************************************************************************
 * BLOCK 10: LASSO REGRESSION MODEL
 **************************************************************************/

/* Define categorical predictors for LASSO */
%let catvar_lasso = beds_cat bedrooms_cat bathrooms_cat
                    Property_CAT Room_CAT
                    region3 host_count_cat
                    instant_bookable
                    host_is_superhost host_has_profile_pic host_identity_verified;

/* Fit LASSO model with SBC selection */
title "LASSO Regression Model - Log(Price) Prediction";
title2 "Variable Selection using SBC Criterion";

ODS GRAPHICS ON;

proc glmselect data=atx.train
               outdesign(addinputvars)=atx.reg_design_log
               plots(stepaxis=normb)=all;
    class &catvar_lasso.;
    model price_log = &numvar. &catvar_lasso.
          / selection=lasso(choose=SBC stop=none) 
            stats=all;
    output out=atx.train_score_log predicted=p_price_log residual=r_price_log;
    score data=atx.test predicted residual out=atx.test_score_log;
run;

title;


/**************************************************************************
 * BLOCK 11: LASSO REGRESSION DIAGNOSTICS
 **************************************************************************/

title "LASSO Regression Diagnostics - Assumption Checks";

/* Calculate standardized residuals */
proc sql noprint;
    select std(r_price_log) into :res_std
    from atx.train_score_log;
quit;

data atx.diagnostics;
    set atx.train_score_log;
    std_residual = r_price_log / &res_std;
run;

/* Residual plot */
proc sgplot data=atx.diagnostics;
    scatter x=p_price_log y=r_price_log / transparency=0.3 markerattrs=(color=steelblue);
    refline 0 / axis=y lineattrs=(color=red pattern=dash);
    xaxis label="Predicted Log(Price)";
    yaxis label="Residuals";
    title2 "Residual Plot - Homoscedasticity Check";
run;

/* Normality assessment */
proc univariate data=atx.diagnostics normal;
    var r_price_log;
    histogram r_price_log / normal;
    qqplot r_price_log / normal(mu=est sigma=est);
    title2 "Normality Assessment - Q-Q Plot";
run;

/* Fitted vs Actual plot */
proc sgplot data=atx.diagnostics;
    scatter x=price_log y=p_price_log / transparency=0.3 markerattrs=(color=steelblue);
    lineparm x=0 y=0 slope=1 / lineattrs=(color=red pattern=dash);
    xaxis label="Actual Log(Price)";
    yaxis label="Predicted Log(Price)";
    title2 "Predicted vs Actual Values";
run;

title;


/**************************************************************************
 * BLOCK 12: PERFORMANCE METRIC CALCULATION MACRO
 **************************************************************************/

%macro calc_metrics(input_ds, output_prefix);
    /* Calculate errors */
    data atx.&output_prefix._eval;
        set &input_ds;
        residual_error = price_log - p_price_log;
        squared_error = residual_error ** 2;
        actual_price = exp(price_log);
        predicted_price = exp(p_price_log);
        price_error = actual_price - predicted_price;
        price_error_sq = price_error ** 2;
        keep price_log p_price_log residual_error squared_error 
             actual_price predicted_price price_error price_error_sq;
    run;
    
    /* Summary statistics */
    proc means data=atx.&output_prefix._eval n mean std min max;
        var residual_error squared_error price_error;
        title3 "Error Distribution Summary";
    run;
    
    /* Calculate RMSE and R² */
    proc means data=atx.&output_prefix._eval noprint;
        var price_log squared_error actual_price price_error_sq price_error;
        output out=atx.&output_prefix._stats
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
    
    data atx.&output_prefix._metrics;
        set atx.&output_prefix._stats;
        RMSE_Log = sqrt(MSE_Log);
        SST_Log = Var_Log_Price * (N-1);
        R_Squared_Log = 1 - (SSE_Log / SST_Log);
        RMSE_Price = sqrt(MSE_Price);
        format Mean_Price RMSE_Price MAE_Price dollar10.2;
        format RMSE_Log R_Squared_Log 8.4;
        keep N Mean_Log_Price RMSE_Log R_Squared_Log Mean_Price RMSE_Price MAE_Price;
        label N = "Observations"
              RMSE_Log = "RMSE (log scale)"
              R_Squared_Log = "R-Square"
              RMSE_Price = "RMSE ($)"
              MAE_Price = "MAE ($)";
    run;
    
    proc print data=atx.&output_prefix._metrics noobs label;
        title3 "%upcase(&output_prefix) Set Performance Metrics";
    run;
%mend;


/**************************************************************************
 * BLOCK 13: LASSO MODEL EVALUATION
 **************************************************************************/

title "LASSO Model Performance Evaluation";

/* Calculate training metrics */
%calc_metrics(atx.train_score_log, train);

/* Calculate test metrics */
%calc_metrics(atx.test_score_log, test);

/* Compare training vs test */
data atx.performance_comparison;
    set atx.train_metrics (in=a) atx.test_metrics (in=b);
    length Dataset $10;
    if a then Dataset = "Training";
    if b then Dataset = "Test";
run;

proc print data=atx.performance_comparison noobs label;
    var Dataset N RMSE_Log R_Squared_Log RMSE_Price MAE_Price;
    title2 "Training vs Test Performance Comparison";
run;

title;


/**************************************************************************
 * BLOCK 14: LASSO VARIABLE SELECTION SUMMARY
 **************************************************************************/

title "LASSO Variable Selection Summary";

/* Extract selected variables */
ods output ParameterEstimates=atx.selected_vars;
proc glmselect data=atx.train;
    class &catvar_lasso.;
    model price_log = &numvar. &catvar_lasso.
          / selection=lasso(choose=SBC stop=none);
run;

data atx.variable_selection;
    set atx.selected_vars;
    where Parameter ne 'Intercept';
    length Selection_Status $10;
    if Estimate ne 0 then Selection_Status = "Retained";
    else Selection_Status = "Omitted";
    keep Parameter Estimate Selection_Status;
run;

/* Summary counts */
proc freq data=atx.variable_selection;
    tables Selection_Status / nocum;
    title2 "Variable Selection Summary";
run;

/* List retained variables */
proc print data=atx.variable_selection noobs;
    where Selection_Status = "Retained";
    var Parameter Estimate;
    title2 "Retained Predictors and Coefficients";
    format Estimate 8.4;
run;

title;

ODS GRAPHICS OFF;


/**************************************************************************
 * BLOCK 15: DECISION TREE MODEL
 **************************************************************************/

/* Define predictors for tree-based models (raw features) */
%let numvar_tree = accommodates
                   beds bedrooms bathrooms
                   availability_30 availability_60 availability_90 availability_365
                   estimated_occupancy_l365d estimated_revenue_l365d
                   minimum_nights maximum_nights;

%let catvar_tree = property_type room_type
                   neighbourhood_cleansed
                   instant_bookable
                   host_is_superhost host_has_profile_pic host_identity_verified;

/* Build decision tree with internal validation */
title "Decision Tree Model - Log(Price) Prediction";

ODS GRAPHICS ON;

proc hpsplit data=atx.train seed=42;
    class &catvar_tree.;
    model price_log = &numvar_tree. &catvar_tree.;
    prune costcomplexity;
    partition fraction(test=0.2 validate=0.2 seed=42);
run;

ODS GRAPHICS OFF;

/* Create performance summary */
data atx.tree_performance;
    length Dataset $12;
    Dataset = "Training"; ASE_Log = 0.1130; RMSE_Log = sqrt(ASE_Log); output;
    Dataset = "Test"; ASE_Log = 0.1888; RMSE_Log = sqrt(ASE_Log); output;
    format RMSE_Log ASE_Log 8.4;
run;

proc print data=atx.tree_performance noobs label;
    var Dataset RMSE_Log ASE_Log;
    title2 "Decision Tree Performance Metrics";
run;

/* Create comparison datasets */
%macro create_tree_metrics(dataset_type, ase_value);
    data atx.&dataset_type._tree_metrics;
        length Model $20;
        Model = "Decision Tree";
        N = .; RMSE_Log = sqrt(&ase_value); ASE_Log = &ase_value;
        Pseudo_R2_Log = .; Mean_Log_Price = .; Mean_Price = .;
        RMSE_Price = .; MAE_Price = .;
        format RMSE_Log ASE_Log 8.4;
        keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
    run;
%mend;

%create_tree_metrics(train, 0.1130);
%create_tree_metrics(test, 0.1888);

title;


/**************************************************************************
 * BLOCK 15: RANDOM FOREST MODEL
 **************************************************************************/

title "Random Forest Model - Log(Price) Prediction";

ODS GRAPHICS ON;

proc hpforest data=atx.train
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
    ods output fitstatistics=atx.rf_fit_stats;
run;

ODS GRAPHICS OFF;

/* Extract final model statistics */
data atx.rf_final;
    set atx.rf_fit_stats end=last;
    if last;
run;

/* Create performance summary */
data atx.rf_performance;
    set atx.rf_final;
    length Dataset $12;
    Dataset = "Training"; ASE_Log = PredAll; RMSE_Log = sqrt(PredAll); output;
    Dataset = "OOB"; ASE_Log = PredOob; RMSE_Log = sqrt(PredOob); output;
    format RMSE_Log ASE_Log 8.4;
    keep Dataset RMSE_Log ASE_Log;
run;

proc print data=atx.rf_performance noobs label;
    var Dataset RMSE_Log ASE_Log;
    title2 "Random Forest Performance Metrics";
    footnote "OOB = Out-of-Bag validation";
run;

/* Create comparison datasets */
data atx.train_rf_metrics;
    set atx.rf_final;
    length Model $20;
    Model = "Random Forest";
    N = .; RMSE_Log = sqrt(PredAll); ASE_Log = PredAll;
    Pseudo_R2_Log = .; Mean_Log_Price = .; Mean_Price = .;
    RMSE_Price = .; MAE_Price = .;
    format RMSE_Log ASE_Log 8.4;
    keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
run;

data atx.test_rf_metrics;
    set atx.rf_final;
    length Model $20;
    Model = "Random Forest";
    N = .; RMSE_Log = sqrt(PredOob); ASE_Log = PredOob;
    Pseudo_R2_Log = .; Mean_Log_Price = .; Mean_Price = .;
    RMSE_Price = .; MAE_Price = .;
    format RMSE_Log ASE_Log 8.4;
    keep Model N RMSE_Log ASE_Log Pseudo_R2_Log Mean_Log_Price Mean_Price RMSE_Price MAE_Price;
run;

title;
footnote;


/**************************************************************************
 * BLOCK 16: MODEL COMPARISON AND EVALUATION
 **************************************************************************/

title "Model Performance Comparison";
title2 "Comparing LASSO, Decision Tree, and Random Forest";

/* Combine all training metrics */
data atx.all_train_metrics;
    set atx.train_metrics (in=lasso)
        atx.train_tree_metrics (in=tree)
        atx.train_rf_metrics (in=rf);
    
    Dataset = "Training";
    
    if lasso then Model = "1_LASSO";
    if tree then Model = "2_Decision_Tree";
    if rf then Model = "3_Random_Forest";
run;

/* Combine all test metrics */
data atx.all_test_metrics;
    set atx.test_metrics (in=lasso)
        atx.test_tree_metrics (in=tree)
        atx.test_rf_metrics (in=rf);
    
    Dataset = "Test";
    
    if lasso then Model = "1_LASSO";
    if tree then Model = "2_Decision_Tree";
    if rf then Model = "3_Random_Forest";
run;

/* Combined dataset */
data atx.all_metrics;
    set atx.all_train_metrics atx.all_test_metrics;
run;

/* Training Set Comparison */
proc print data=atx.all_train_metrics noobs label;
    var Model N RMSE_Log RMSE_Price MAE_Price;
    title3 "Training Set Performance (Goodness of Fit)";
    format RMSE_Log 8.4;
run;

/* Test Set Comparison */
proc print data=atx.all_test_metrics noobs label;
    var Model N RMSE_Log;
    title3 "Test Set Performance - Predictive Accuracy";
    footnote "Lower RMSE = Better predictions";
    footnote2 "Note: Decision Tree uses internal test partition, Random Forest uses OOB validation";
    format RMSE_Log 8.4;
run;


/**************************************************************************
 * BLOCK 17: VISUALIZATION OF MODEL PERFORMANCE
 **************************************************************************/

ODS GRAPHICS ON;

/* Train vs Test Comparison for All Models */
title "Model Comparison: Training vs Test RMSE";
title2 "Lower RMSE = Better Performance";

proc sort data=atx.all_metrics out=atx.metrics_sorted;
    by Model Dataset;
run;

proc sgplot data=atx.metrics_sorted;
    vbar Model / response=RMSE_Log group=Dataset groupdisplay=cluster datalabel;
    xaxis label="Model" 
          values=("1_LASSO" "2_Decision_Tree" "3_Random_Forest")
          valuesdisplay=("LASSO" "Decision Tree" "Random Forest");
    yaxis label="RMSE (log scale)" grid;
    keylegend / title="Dataset";
    format RMSE_Log 8.4;
run;

ODS GRAPHICS OFF;


/**************************************************************************
 * BLOCK 18: OVERFITTING ANALYSIS
 **************************************************************************/

title "Overfitting Analysis";
title2 "Percent Increase from Training to Test RMSE";

proc sql;
    create table atx.overfitting_summary as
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
    from atx.all_train_metrics as a
    inner join atx.all_test_metrics as b
        on a.Model = b.Model
    order by Test_RMSE;
quit;

proc print data=atx.overfitting_summary noobs;
    var Model Train_RMSE Test_RMSE RMSE_Increase Pct_Increase Assessment;
    title3 "Lower percent increase = Better generalization";
    footnote "Good: <5% | Acceptable: 5-10% | Concern: >10%";
run;


/**************************************************************************
 * BLOCK 19: FINAL MODEL RECOMMENDATION
 **************************************************************************/

title "Model Selection Summary";

/* Identify best model based on test RMSE */
proc sql noprint;
    select Model, RMSE_Log
    into :best_model, :best_rmse_log
    from atx.all_test_metrics
    having RMSE_Log = min(RMSE_Log);
quit;

/* Create summary table */
data atx.model_recommendation;
    length Metric $40 Value $50;
    Metric = "Best Model"; Value = "&best_model"; output;
    Metric = "Test RMSE (log scale)"; Value = "&best_rmse_log"; output;
    Metric = "Selection Criterion"; Value = "Lowest Test RMSE"; output;
run;

proc print data=atx.model_recommendation noobs;
    var Metric Value;
    title2 "Recommended Model for Price Prediction";
run;

title;
footnote;


/**************************************************************************
                                END OF ANALYSIS
 **************************************************************************/
