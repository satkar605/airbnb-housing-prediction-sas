/* Point atx to a folder */
libname atx "/home/u64132146/sasuser.v94/keep-atx-weird";

/* Import the listings.csv into the ATX library */
proc import datafile="/home/u64132146/sasuser.v94/keep-atx-weird/listings.xlsx"
	out=atx.listings
	dbms=xlsx
	replace;
	getnames=yes;
run;

proc contents data=atx.listings;
run;

/* Make LATITUDE numeric (comma15.5) by renaming the incoming char var */
data atx.listings;
  set atx.listings(rename=(latitude=latitude_char));
  latitude = input(latitude_char, comma15.5);  /* numeric */
  drop latitude_char;
  format latitude comma15.5;
run;

/* sanity check */
proc contents data=atx.listings; run;
proc means data=atx.listings n nmiss; var latitude; run;





