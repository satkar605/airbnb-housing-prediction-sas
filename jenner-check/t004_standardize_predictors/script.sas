/* Numeric predictors */
%let numvar =
    accommodates
    availability_30 availability_60 availability_90 availability_365 availability_eoy
    beds_per_accom bath_per_accom
    estimated_occupancy_l365d estimated_revenue_l365d
    minimum_nights maximum_nights;
    
proc means data=atx.listings_final (keep = &numvar.) n nmiss min max mean median std;


/* Standardize predictors only */
proc stdize data=atx.listings_final
            out=atx.listings_std
            method=std;
   var accommodates availability_30 availability_60 availability_90 availability_365
       availability_eoy beds_per_accom bath_per_accom
       estimated_occupancy_l365d estimated_revenue_l365d
       minimum_nights maximum_nights;
run;

    
proc means data=atx.listings_std (keep = &numvar.) n nmiss min max mean median std;
