/* Develop an 80-20 split */
proc surveyselect data=atx.listings_final samprate=0.20 seed=42
	out=full outall method=srs;
run;

/* Create the train and test sets */
data train test;
	set full;
		if selected=0 then output train;
		else output test;
		drop selected;
run;

proc contents data=work.train;

