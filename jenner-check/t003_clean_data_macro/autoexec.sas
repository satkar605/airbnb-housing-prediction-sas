/* cap input rows for the captured run */
options obs=100;

/* ---- mock atx.listings: small synthetic Austin-TX Airbnb sample ---- */
/* Column shapes/types match what the pipeline reads. Values are invented.  */
/* Pipe-delimited so property_type / room_type can hold real spaced labels.  */
libname atx (work);   /* atx just points at WORK for the captured run */

data atx.listings;
    length property_type $28 room_type $16 neighbourhood_cleansed $8
           instant_bookable $1 host_is_superhost $1 host_has_profile_pic $1
           host_identity_verified $1 has_availability $1;
    infile datalines dsd dlm='|';
    input price accommodates beds bedrooms bathrooms
          property_type $ room_type $ neighbourhood_cleansed $
          instant_bookable $ host_is_superhost $ host_has_profile_pic $
          host_identity_verified $ has_availability $
          host_listings_count minimum_nights maximum_nights
          availability_30 availability_60 availability_90 availability_365
          availability_eoy estimated_occupancy_l365d estimated_revenue_l365d
          latitude;
    datalines;
150|4|2|2|1|Entire home|Entire home/apt|78704|t|t|t|t|t|1|2|365|10|25|50|200|180|120|18000|30.25
89|2|1|1|1|Entire condo|Entire home/apt|78702|f|f|t|t|t|3|1|90|5|15|40|300|250|200|17800|30.26
320|6|3|3|2|Entire home|Entire home/apt|78703|t|t|t|t|t|1|3|365|20|40|70|220|190|90|28800|30.30
65|2|1|1|1|Private room in home|Private room|78705|f|f|f|t|t|12|1|30|8|20|45|250|220|150|9750|30.28
210|4|2|2|2|Entire townhouse|Entire home/apt|78701|t|t|t|t|t|2|2|180|15|30|55|210|185|110|23100|30.27
45|1|1|1|1|Private room|Private room|78751|f|f|t|f|t|5|1|31|3|10|30|200|175|210|9450|30.31
275|5|3|2|2|Entire home|Entire home/apt|78746|t|t|t|t|t|1|2|365|25|45|75|240|205|100|27500|30.35
99|2|2|1|1|Entire loft|Entire home/apt|78704|f|t|t|t|t|1|2|120|12|22|48|260|230|160|15840|30.24
185|4|2|2|1|Entire home|Entire home/apt|78745|t|f|t|t|t|4|3|365|18|35|60|230|200|130|24050|30.20
55|2|1|1|1|Room in hotel|Private room|78701|t|t|t|t|t|30|1|14|5|12|28|180|160|240|13200|30.27
.|3|.|2|1|Entire condo|Entire home/apt|78702|f|f|t|t|t|2|2|90|9|18|42|270|235|.|16200|30.26
130|4|2|2|.|Entire home|Entire home/apt|78748|t|t|f|t|t|1|4|365|14|28|52|215|188|115|.|30.18
72|2|1|.|1|Private room in home|Private room|78753|f|f|t|t|t|8|1|60|6|16|38|240|210|140|10080|30.36
240|6|4|3|2|Entire home|Entire home/apt|78735|t|t|t|t|t|1|2|365|22|42|68|225|195|95|26400|30.24
88|2|1|1|1|Entire guest suite|Entire home/apt|78722|f|t|t|t|t|3|1|45|7|17|40|255|225|155|14080|30.28
310|8|4|4|3|Entire home|Entire home/apt|78733|t|t|t|t|t|1|3|365|28|50|80|235|200|88|29450|30.32
60|1|1|1|1|Shared room in home|Shared room|78741|f|f|f|f|t|15|1|31|4|11|29|195|170|220|9000|30.21
195|4|2|2|2|Entire rental unit|Entire home/apt|78703|t|t|t|t|t|2|2|200|16|32|58|218|190|105|23400|30.29
115|3|2|1|1|Entire condo|Entire home/apt|78704|f|t|t|t|t|1|2|150|11|24|50|262|232|145|16560|30.25
78|2|1|1|1|Private room in home|Private room|78723|f|f|t|t|t|6|1|90|9|19|44|248|218|165|10920|30.27
260|5|3|2|2|Entire home|Entire home/apt|78746|t|t|t|t|t|1|2|365|24|44|72|228|198|92|26000|30.34
52|1|1|1|1|Private room|Private room|78752|f|f|t|f|t|10|1|30|5|13|32|205|178|200|8320|30.33
170|4|2|2|1|Entire townhouse|Entire home/apt|78745|t|t|t|t|t|3|3|365|17|33|56|222|192|108|22100|30.19
95|2|2|1|1|Entire loft|Entire home/apt|78702|f|t|t|t|t|1|2|110|13|23|49|258|228|158|15200|30.26
225|6|3|3|2|Entire home|Entire home/apt|78731|t|t|t|t|t|1|2|365|21|41|66|226|196|96|24750|30.37
68|2|1|1|1|Private room|Private room|78705|f|f|f|t|t|9|1|45|6|15|36|235|205|175|9520|30.28
290|6|4|3|2|Entire home|Entire home/apt|78703|t|t|t|t|t|1|3|365|26|48|78|232|200|90|28950|30.30
82|2|1|1|1|Entire condo|Entire home/apt|78704|f|t|t|t|t|2|2|90|10|20|46|252|222|150|14760|30.25
145|4|2|2|1|Entire home|Entire home/apt|78748|t|f|t|t|t|5|3|365|15|30|54|220|190|112|20300|30.17
58|1|1|1|1|Private room|Private room|78751|f|f|t|t|t|11|1|31|4|12|30|210|182|195|8700|30.31
;
run;

/* upstream 02+03 steps that produce atx.listings_imputed2, the macro's input */
/* build atx.listings_clean from mock atx.listings (per upstream 02) */
data atx.listings_clean;
    set atx.listings;
    where 29 le price le 2384;
    price_log = log(price);
run;

/* build atx.listings_imputed2 from atx.listings_clean (per upstream 03) */
/* group-mean imputation for beds/bedrooms/bathrooms by accommodates */
proc means data=atx.listings_clean nway noprint;
    class accommodates;
    var beds bedrooms bathrooms;
    output out=accom_means mean=mean_beds mean_bedrooms mean_bathrooms;
run;

proc sort data=atx.listings_clean; by accommodates; run;
proc sort data=accom_means;         by accommodates; run;

data atx.listings_imputed;
    merge atx.listings_clean(in=a) accom_means(in=b);
    by accommodates;
    if missing(beds)      then beds      = mean_beds;
    if missing(bedrooms)  then bedrooms  = mean_bedrooms;
    if missing(bathrooms) then bathrooms = mean_bathrooms;
    beds      = round(beds, 1);
    bedrooms  = round(bedrooms, 1);
    bathrooms = round(bathrooms, 0.5);
    drop mean_beds mean_bedrooms mean_bathrooms _TYPE_ _FREQ_;
run;

/* impute host_is_superhost by nearest mean price_log (per upstream 03) */
proc means data=atx.listings_imputed nway noprint;
    class host_is_superhost;
    var price_log;
    output out=price_ref mean=mean_price_log;
run;

proc sql noprint;
    select mean_price_log into :mean_log_false from price_ref where host_is_superhost='f';
    select mean_price_log into :mean_log_true  from price_ref where host_is_superhost='t';
quit;

data atx.listings_imputed2;
    set atx.listings_imputed;
    if missing(host_is_superhost) then do;
        if abs(price_log - &mean_log_true) < abs(price_log - &mean_log_false)
            then host_is_superhost = 't';
        else host_is_superhost = 'f';
    end;
run;
