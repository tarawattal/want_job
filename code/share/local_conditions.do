* Reset settings and initialize log file
launch, path("share/local_conditions")

*-------------------------------------------------------------------------------
* Description: Show how job-wanting varies with local unemployment rates.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Prepare state unemployment rates
	use "$basepath/data/derived/laus_state_fips_monthly.dta", clear
	gen urate = unemp/(unemp + emp)

	* Calculate unemployment rates net of state/year-month effects
	quietly reg urate i.state_fips i.tm
	predict urate_resid, resid
	keep state_fips tm urate urate_resid

	* Store for merging
	tempfile states
	save `states'

	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm wtfinl age state_fips wantjob wantjob_reason

	* Focus on prime-age adults
	keep if inrange(age, 25, 54)

	* Tag NLF-job-wanters who cite matching issuesattached)
	gen wjtotal = 100 * (wantjob == 1)
	gen wjmatch = 100 * (wantjob == 1 & wantjob_reason == 1)
	gen wjother = 100 * (wantjob == 1 & wantjob_reason != 1)

	* Aggregate to the state x year x month level
	gcollapse (mean) wj* (rawsum) wtfinl [pw = wtfinl], by(state_fips tm)

	* Calculate mismatch rates net of state/year-month effects
	foreach v of varlist wj* {
		quietly reg `v' i.state_fips i.tm [aw = wtfinl]
		predict `v'_resid, resid
	}

	* Merge in state unemployment rates
	merge 1:1 state_fips tm using `states', assert(2 3) keep(3) nogenerate

	* Store plotting points
	save "$basepath/models/share/local_conditions/points.dta", replace
}

* Plot relationship between unemployment and mismatch
foreach k of numlist 1 2 {
	if `k' == 1 {
		local klbl "Raw"
		local sfx
		local yrange "0 3"
		local ylabel "0(0.5)3"
		local yline
	}
	else if `k' == 2 {
		local klbl "Residualized"
		local sfx "_resid"
		local yrange "-0.5 0.5"
		local ylabel "-0.5(0.25)0.5"
		local yline "yline(0)"
	}

	* Load plotting points
	use "$basepath/models/share/local_conditions/points.dta", clear

	* Group state-months into ventiles of unemployment rate
	sort urate`sfx'
	gen byte ventile = ceil(20 * _n/_N)

	* Compute job-wanting rate by binned unemployment rate
	gcollapse (mean) wj* [pw = wtfinl], by(ventile)

	* Plot relationship
	#delimit ;
	twoway
		(connected wjtotal`sfx' ventile)
		(connected wjmatch`sfx' ventile)
		(connected wjother`sfx' ventile),
		title("{bf:`klbl'}")
		xtitle("Ventile of local unemployment rate")
		xscale(range(0 21))
		xlabel(1 5(5)20)
		ytitle("")
		yscale(range(`yrange'))
		ylabel(`ylabel')
		`yline'
		legend(size(*0.8) rows(1) label(1 "Any reason") label(2 "Job prospects") label(3 "Other reason"));
	#delimit cr

	tempfile g`k'
	graph save "`g`k''", replace
}

grc1leg "`g1'" "`g2'", l1title("Non-participant, wants a job (% of pop.)", size(*0.8))
nicepdf "$basepath/output/share/local_conditions.pdf", panels(2) nocrop replace

* Close the log file
unlaunch
