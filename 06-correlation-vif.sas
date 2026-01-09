/*********************************************/
/* 1. CORRELATION MATRIX — RAW VARIABLES     */
/*********************************************/
/* title "Correlation Matrix – Raw Numeric Predictors (atx.listings_final)"; */
/* proc corr data=atx.listings_final nosimple pearson */
/*           plots=matrix(histogram); */
/*     var &numvar.; */
/* run; */
/* title; */

/*********************************************/
/* 2. CORRELATION MATRIX — STANDARDIZED VARS */
/*********************************************/
title "Correlation Matrix – Standardized Predictors (atx.listings_std)";
proc corr data=atx.listings_std nosimple pearson
          plots=matrix(histogram);
    var &numvar.;
run;
title;

/*********************************************/
/* 3. VIF CHECK — RAW VARIABLES              */
/* (Need a response var: price or price_log) */
/*********************************************/
/* title "VIF — Raw Predictors (atx.listings_final)"; */
/* proc reg data=atx.listings_final; */
/*     model price_log = &numvar. / vif tol; */
/*     use price if that is your target; here price_log is more common */
/* run; */
/* quit; */
/* title; */

/*********************************************/
/* 4. VIF CHECK — STANDARDIZED VARIABLES     */
/*********************************************/
title "VIF — Standardized Predictors (atx.listings_std)";
proc reg data=atx.listings_std;
    model price_log = &numvar. / vif tol;
run;
quit;
title;
