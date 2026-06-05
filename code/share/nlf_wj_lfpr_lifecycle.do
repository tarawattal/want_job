* Reset settings and initialize log file
launch, path("share/nlf_wj_lfpr_lifecycle")

*-------------------------------------------------------------------------------
* Description: Plot the evolution over the life cycle in the gender gaps in
* job-wanting and labor force participation.
*-------------------------------------------------------------------------------


* Prepare estimates
*-------------------------------------------------------------------------------

if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear

	* Calculate job-wanting and non-participation by sex x age
	gcollapse (mean) wantjob nlf [pw = wtfinl], by(female age)

	* Compute the gender gap in each outcome
	reshape wide wantjob nlf, i(age) j(female)

	gen wantjob_gap = 100 * (wantjob1 - wantjob0)
	gen nlf_gap = 100 * (nlf1 - nlf0)

	* Store plotting points
	save "$basepath/models/share/nlf_wj_lfpr_lifecycle/points.dta", replace
}

* Load the plotting points
use "$basepath/models/share/nlf_wj_lfpr_lifecycle/points.dta", clear

* Plot the gender gaps
#delimit ;
twoway
	(line wantjob_gap age, yaxis(1))
	(line nlf_gap age, yaxis(2)),
	xtitle("Age")
	xlabel(15(5)75 80 "80+")
	xtick(15(1)80)
	ytitle("Percentage points", axis(1))
	ytitle("Percentage points", axis(2))
	ylabel(-1(0.5)1, axis(1))
	ylabel(-20(5)20, axis(2))
	yline(0)
	legend(rows(1)
		label(1 "Gender gap in job-wanting")
		label(2 "Gender gap in non-participation"));
#delimit cr

nicepdf "$basepath/output/share/nlf_wj_lfpr_lifecycle.pdf", panels(1) indirect nocrop replace
