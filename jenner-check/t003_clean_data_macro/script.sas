%macro clean_data(input=, output=);

/* Build cleaned, engineered dataset in one pass */
data &output.;
    set &input.;

    /* ========== Host listings cleanup ========== */
    if host_listings_count = . then host_listings_count = 1;
    if host_listings_count le 1 then host_count_cat = 'Level 1';
    else if host_listings_count le 10 then host_count_cat = 'Level 2';
    else host_count_cat = 'Level 3';

    /* ========== Night limits caps ========== */
    if maximum_nights > 1125 then maximum_nights = 1124;
    if minimum_nights > 31   then minimum_nights  = 31;

    /* ========== Availability cleanup ========== */
    if availability_30  = . then availability_30  = 0;
    if availability_60  = . then availability_60  = 0;
    if availability_90  = . then availability_90  = 0;
    if availability_365 = . then availability_365 = 0;

    /* ========== Ratios (compute BEFORE categorization) ========== */
    if beds       not in (., 0) then beds_per_accom = accommodates / beds;
    else beds_per_accom = 0;

    if bathrooms  not in (., 0) then bath_per_accom = accommodates / bathrooms;
    else bath_per_accom = 0;

    /* ========== Categorical buckets (exact bucketing logic) ========== */
    length beds_cat $12 bedrooms_cat $12 bathrooms_cat $18;

    /* Beds */
    if 0 <= beds <= 1 then beds_cat = '0–1 Bed';
    else if beds = 2  then beds_cat = '2 Beds';
    else if beds = 3  then beds_cat = '3 Beds';
    else if beds >= 4 then beds_cat = '4+ Beds';

    /* Bedrooms */
    if bedrooms <= 1   then bedrooms_cat = '0–1 Bedroom';
    else if bedrooms=2 then bedrooms_cat = '2 Bedrooms';
    else if bedrooms=3 then bedrooms_cat = '3 Bedrooms';
    else if bedrooms>=4 then bedrooms_cat = '4+ Bedrooms';

    /* Bathrooms (two levels) */
    if bathrooms <= 1 then bathrooms_cat = 'Single Bathroom';
    else if bathrooms > 1 then bathrooms_cat = 'Multiple Bathrooms';

    /* ========== Room/Property categorical handling ========== */
    length Property_CAT $20 Room_CAT $20;

    /* Property type collapsed */
    if property_type in (
        'Entire home','Entire rental unit','Entire condo','Entire townhouse',
        'Entire loft','Entire guesthouse','Entire guest suite','Entire cottage',
        'Entire bungalow','Entire cabin','Entire chalet','Entire villa',
        'Entire vacation home'
    ) then Property_CAT = 'Residential';
    else if property_type in (
        'Room in hotel','Room in boutique hotel','Room in aparthotel',
        'Entire serviced apartment','Private room in resort','Entire resort',
        'Aparthotel','Hotel','Serviced apartment','Resort'
    ) then Property_CAT = 'Hospitality';
    else if property_type in (
        'Camper/RV','Private room in camper/rv','Campsite','Tent',
        'Private room in tent','Tiny home','Private room in tiny home',
        'Treehouse','Yurt','Farm stay','Boat','Houseboat','Bus','Barn',
        'Shipping container','Tipi','Tower','Casa particular',
        'Private room in bungalow','Private room in cabin','Private room in condo',
        'Private room in guesthouse','Private room in home','Private room in rental unit',
        'Private room in serviced apartment','Private room in townhouse',
        'Shared room in home','Shared room in hostel','Shared room in rental unit',
        'Shared room in cabin'
    ) then Property_CAT = 'Alternative';
    else Property_CAT = 'Other';
    
    /* RUN THIS ALTERNATIVELY TO FIX THE CLASS DISTRIBUTION */
   /* Collapse Property_CAT to 2 levels */
	if Property_CAT ne '' then do;
    	if Property_CAT = 'Residential' then Property_CAT = 'Residential';
    	else Property_CAT = 'Non-Residential';   /* combines Hospitality, Alternative, Other */
	end;

/*     Room type collapsed */
    if room_type = 'Entire home/apt' then Room_CAT = 'Entire home/apt';
    else if room_type = 'Private room' then Room_CAT = 'Private room';
    else Room_CAT = 'Other';
    
    /* RUN THIS ALTERNATIVELY TO FIX THE CLASS DISTRIBUTION */
/* Collapse Room_CAT to 2 levels */
if Room_CAT ne '' then do;
    if Room_CAT = 'Entire home/apt' then Room_CAT = 'Entire home/apt';
    else Room_CAT = 'Non-entire';            /* combines Private room + Other */
end;


    /* ========== Boolean flags: impute missing then 0/1 indicators ========== */
    if strip(has_availability)       = '' then has_availability       = 't';
    if strip(host_has_profile_pic)   = '' then host_has_profile_pic   = 'f';
    if strip(instant_bookable)       = '' then instant_bookable       = 'f';
    if strip(host_is_superhost)      = '' then host_is_superhost      = 'f';
    if strip(host_identity_verified) = '' then host_identity_verified = 'f';

    has_availability_ind   = (has_availability       = 't');
    instant_bookable_ind   = (instant_bookable       = 't');
    host_superhost_ind     = (host_is_superhost      = 't');
    host_profile_pic_ind   = (host_has_profile_pic   = 't');
    host_id_verified_ind   = (host_identity_verified = 't');

    /* ========== Geographic collapse: 3 regions from ZIPs ========== */
    length region3 $20;
    select (neighbourhood_cleansed);
        /* Central Core */
        when ('78701','78702','78703','78704','78705','78712')
            region3 = 'Central Core';

        /* North/West */
        when ('78717','78726','78727','78728','78729','78730','78731','78732','78733',
              '78734','78735','78736','78737','78738','78739','78746','78750','78759')
            region3 = 'North/West';

        /* South/East (incl. airport and NE/N blocks) */
        when ('78719','78721','78722','78723','78724','78725','78741','78742','78744',
              '78745','78747','78748','78749','78751','78752','78753','78754','78756',
              '78757','78758')
            region3 = 'South/East';

        otherwise region3 = 'Other';
    end;

    /* ======= No log or polynomial features retained ======= */

    /* ========== Drop unneeded raw fields ========== */
    drop
      /* IDs, URLs, text blobs */
      id listing_url name description neighborhood_overview amenities picture_url
      host_id host_url host_thumbnail_url host_picture_url host_name host_about
      host_verifications host_location host_neighbourhood

      /* scrape/metadata */
      scrape_id source last_scraped calendar_last_scraped calendar_updated

      /* dates not modeled */
      host_since first_review last_review

      /* review aggregates (not using) */
      review_scores_accuracy review_scores_checkin review_scores_cleanliness
      review_scores_communication review_scores_location review_scores_rating
      review_scores_value reviews_per_month number_of_reviews
      number_of_reviews_l30d number_of_reviews_ltm number_of_reviews_ly

      /* replace raw host counts with your host_count_cat */
      host_listings_count host_total_listings_count calculated_host_listings_count
      calculated_host_listings_count_e calculated_host_listings_count_p
      calculated_host_listings_count_s

      /* night meta/avg fields (keeping only minimum_nights & maximum_nights) */
      minimum_maximum_nights maximum_minimum_nights minimum_minimum_nights
      maximum_maximum_nights minimum_nights_avg_ntm maximum_nights_avg_ntm
      maximum_nights_avg_ntm

      /* misc not needed */
      license

      /* geo/text versions not using */
      latitude longitude neighbourhood_group_cleansed

      /* temp loop var */
      i
    ;
run;

%put NOTE: Cleaning complete for dataset=&input., output saved as=&output.;

%mend clean_data;


%clean_data(input=atx.listings_imputed2, output=atx.listings_final);


/* Class distribution for all categorical predictors */
proc freq data=atx.listings_final;
    tables 
        beds_cat
        bedrooms_cat
        bathrooms_cat
        Property_CAT
        Room_CAT
        region3
        instant_bookable
        host_is_superhost
        host_has_profile_pic
        host_identity_verified
    / nocum nopercent;
    title "Class Distribution for Categorical Variables in atx.listings_final";
run;




/* Correlation Analysis */


/* VIF Check */


