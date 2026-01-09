/*----------------------------------------------------------*/
/* Explore Numeric Variables                            */
/*----------------------------------------------------------*/

/* Summary stats for numeric predictors */
proc means data=atx.listings_clean (keep = _numeric_) n nmiss min max mean median std;


/*----------------------------------------------------------*/
/* Explore Categorical Variables                            */
/*----------------------------------------------------------*/

%let catvar = property_type room_type neighbourhood_cleansed 
              instant_bookable host_is_superhost 
              host_has_profile_pic host_identity_verified;
              
              
proc freq data=atx.listings_clean;
    tables &catvar. / nocum nopercent;
    title "Frequency Distribution of Property Type";
run;

/*----------------------------------------------------------*/
/* Handling Missing Values - Numeric                        */
/*----------------------------------------------------------*/

/* Check for missing values before imputation */
proc means data=atx.listings_clean n nmiss;
    var beds bedrooms bathrooms;
    title "Check for Missing Values Before Imputation";
run;

/* Checking for mean by accomodates to establish relationship between amenities variables and accomodates */
proc means data=atx.listings_clean;
    class accommodates;
    var beds;
    output out=accom_stats mean=mean_beds mean_bedrooms mean_bathrooms;
run;

proc sgplot data=atx.listings_clean;
    scatter x=accommodates y=bathrooms / jitter transparency=0.3 markerattrs=(color=lightsteelblue);
    reg x=accommodates y=beds / lineattrs=(thickness=2 color=darkred)
        legendlabel="Linear Trend (R² Shown)";
    xaxis label="Number of Guests (Accommodates)" grid;
    yaxis label="Beds";
    title "Relationship Between Accommodates and Beds";
run;


proc means data=atx.listings_clean;
    class accommodates;
    var bedrooms;
    output out=accom_stats mean=mean_beds mean_bedrooms mean_bathrooms;
run;

proc sgplot data=atx.listings_clean;
    scatter x=accommodates y=bedrooms / jitter transparency=0.3 markerattrs=(color=lightsteelblue);
    reg x=accommodates y=bedrooms / lineattrs=(thickness=2 color=darkred)
        legendlabel="Linear Trend (R² Shown)";
    xaxis label="Number of Guests (Accommodates)" grid;
    yaxis label="Bedrooms";
    title "Relationship Between Accommodates and Bedrooms";
run;


proc means data=atx.listings_clean;
    class accommodates;
    var bathrooms;
    output out=accom_stats mean=mean_beds mean_bedrooms mean_bathrooms;
run;

proc sgplot data=atx.listings_clean;
    scatter x=accommodates y=bathrooms / jitter transparency=0.3 markerattrs=(color=lightsteelblue);
    reg x=accommodates y=bathrooms / lineattrs=(thickness=2 color=darkred)
        legendlabel="Linear Trend (R² Shown)";
    xaxis label="Number of Guests (Accommodates)" grid;
    yaxis label="Bathrooms";
    title "Relationship Between Accommodates and Bathrooms";
run;

/*-----------------------------------------------------------*/
/* Imputing missing values for beds, bedrooms, and bathrooms                   */
/*-----------------------------------------------------------*/


/* Step 1: Compute group level means by accomodates */
proc means data=atx.listings_clean nway;
    class accommodates;
    var beds bedrooms bathrooms;
    output out=accom_means mean=mean_beds mean_bedrooms mean_bathrooms;
run;

/* Step 2: Merge means back and impute missing values */
proc sort data=atx.listings_clean; by accommodates; run;
proc sort data=accom_means; by accommodates; run;

data atx.listings_imputed;
    merge atx.listings_clean(in=a) accom_means(in=b);
    by accommodates;

    /* Impute missing values using group means */
    if missing(beds) then beds = mean_beds;
    if missing(bedrooms) then bedrooms = mean_bedrooms;
    if missing(bathrooms) then bathrooms = mean_bathrooms;

    /* Optional rounding for practical realism */
    beds = round(beds, 1);
    bedrooms = round(bedrooms, 1);
    bathrooms = round(bathrooms, 0.5);

    drop mean_beds mean_bedrooms mean_bathrooms _TYPE_ _FREQ_;
run;

/* Step 3: Verify no missing values exist. */
proc means data=atx.listings_imputed n nmiss;
    var beds bedrooms bathrooms;
    title "Check for Remaining Missing Values After Imputation";
run;

/*-----------------------------------------------------------*/
/* Superhost Influence on Prediction Check                   */
/*-----------------------------------------------------------*/
/* check for missing values */
proc freq data=atx.listings_imputed;
    tables host_is_superhost / missing;
    title "Check for Missing Values in Host_Is_Superhost";
run;

/* t-test for price by host_is_superhost */
proc ttest data=atx.listings_imputed;
    class host_is_superhost;
    var price;
    title "T-Test: Price Difference by Host Superhost Status";
run;


/* t-test for price_log by host_is_superhost */
proc ttest data=atx.listings_imputed;
    class host_is_superhost;
    var price_log;
    title "T-Test: Price Difference by Host Superhost Status";
run;

/*----------------------------------------------------------*/
/* Imputing Missing Values for host_is_superhost                        */
/*----------------------------------------------------------*/

/* Step 1: Calculate group means for reference */
proc means data=atx.listings_imputed nway;
    class host_is_superhost;
    var price_log;
    output out=price_ref mean=mean_price_log;
run;

/* Step 2: Impute missing host_is_superhost */
proc sql;
    select mean_price_log into :mean_log_false from price_ref where host_is_superhost='f';
    select mean_price_log into :mean_log_true from price_ref where host_is_superhost='t';
quit;

data atx.listings_imputed2;
    set atx.listings_imputed;

    /* Impute missing host_is_superhost based on which mean log price it's closer to */
    if missing(host_is_superhost) then do;
        if abs(price_log - &mean_log_true) < abs(price_log - &mean_log_false) then host_is_superhost = 't';
        else host_is_superhost = 'f';
    end;
run;

/* Step 3: Verification that no missing values exist */
proc freq data=atx.listings_imputed2;
    tables host_is_superhost / missing;
    title "Post-Imputation Check: Host_Is_Superhost";
run;

/*----------------------------------------------------------*/
/* Explore Numeric Variables                            */
/*----------------------------------------------------------*/

/* Summary stats for numeric predictors */
proc means data=atx.listings_imputed2 (keep = _numeric_) n nmiss min max mean median std;


/*----------------------------------------------------------*/
/* Explore Categorical Variables                            */
/*----------------------------------------------------------*/

%let catvar = property_type room_type neighbourhood_cleansed 
              instant_bookable host_is_superhost 
              host_has_profile_pic host_identity_verified;
              
              
proc freq data=atx.listings_imputed2;
    tables &catvar. / nocum nopercent;
    title "Frequency Distribution of Property Type";
run;

