* Reset settings and initialize log file
launch, path("share/mismatch_demog_scatter")

*-------------------------------------------------------------------------------
* Description: Show relationship between demographic cells' unemployment rates
* and job-wanting related to matching issues.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm wtfinl female age wbho educ unemp lfp wantjob_reason

	* Focus on prime-age adults
	keep if inrange(age, 25, 54)
	gen byte age_bin = floor(age/5) - 1

	* Tag NLF-job-wanters who cite matching issuesattached)
	gen byte mismatch = (wantjob_reason == 1)

	* Assign individuals to cells
	egen int gid = group(female age_bin wbho educ)

	* Compute unemployment and mismatching rates by cell
	replace unemp = . if lfp == 0
	gcollapse (mean) unemp mismatch (rawsum) wt = wtfinl [pw = wtfinl], by(gid)

	* Express rates in percent terms
	replace unemp = 100 * unemp
	replace mismatch = 100 * mismatch

	* Store plotting points
	save "$basepath/models/share/mismatch_demog_scatter/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/mismatch_demog_scatter/points.dta", clear

* Plot relationship between unemployment and mismatch
#delimit ;
twoway (scatter mismatch unemp, color(ebblue%50)),
	xtitle("Unemployment rate (percent)")
	xscale(range(0 30))
	xlabel(0(5)30)
	ytitle("Wants a job, cites job prospects (pct. of pop.)")
	yscale(range(0 5))
	ylabel(0(1)5)
	plotregion(margin(l=0 b=0))
	xsize(6)
	ysize(5);
#delimit cr

nicepdf "$basepath/output/share/mismatch_demog_scatter.pdf", nocrop replace

* Close the log file
unlaunch
