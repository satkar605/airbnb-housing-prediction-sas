/* Explore the target variable */
proc univariate data=atx.listings; 
	var price;
	histogram;
run;


/* Eliminate outliers and create log-transformed lprice variable */
data atx.listings_clean;
	set atx.listings;
	where 29 le price le 2384;
	price_log = log(price);
run;

/* Explore the target variable after removing variables */
proc univariate data=atx.listings_clean;
	var price;
	histogram;
run;

/* Explore the log-transformed target variable after removing variables */
proc univariate data=atx.listings_clean;
	var price_log;
	histogram;
run;