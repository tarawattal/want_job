* Reset settings and initialize log file
launch, path("share/transition_emp")

*-------------------------------------------------------------------------------
* Description: Plot transition rates to employment among non-participants who
* do/don't want a job and among unemployed workers.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use pid tm wtfinl linked_complete female age emp unemp nlf wantjob using "$basepath/data/derived/cps_basic.dta", clear

	* Tag transitions into employment
	gen byte enter = (F12.emp == 1) if emp == 0 & !missing(F12.emp) & linked_complete == 1

	foreach g in "total" "prime" {
		if "`g'" == "total" local gcond 1
		if "`g'" == "prime" local gcond inrange(age, 25, 54)

		gen byte `g'_ne = 100 * enter if `gcond' & nlf == 1 & wantjob == 0
		gen byte `g'_we = 100 * enter if `gcond' & nlf == 1 & wantjob == 1
		gen byte `g'_ue = 100 * enter if `gcond' & unemp == 1
	}

	* Compute transition probabilities
	gcollapse (mean) total_* prime_* [pw = wtfinl], by(tm)
	tsset tm

	* Take moving averages
	foreach v of varlist total_* prime_* {
		tssmooth ma `v'_ma = `v', window (5, 1, 6)
	}

	* Store plotting points
	save "$basepath/models/share/transition_emp/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/transition_emp/points.dta", clear

* Drop periods with invalid longitudinal links
keep if tm >= tm(1996m7)

* Plot transitions to employment
foreach g in "total" "prime" {
	#delimit ;
	twoway
		(scatteri 70 `=tm(2001m03)' 70 `=tm(2001m11)', bcolor(gs12) recast(area))
		(scatteri 70 `=tm(2007m12)' 70 `=tm(2009m06)', bcolor(gs12) recast(area))
		(scatteri 70 `=tm(2020m02)' 70 `=tm(2020m04)', bcolor(gs12) recast(area))
		(line `g'_ne tm, color("scheme p1"))
		(line `g'_we tm, color("scheme p2"))
		(line `g'_ue tm, color("scheme p3")),
		xtitle("")
		xlabel(`=tm(1995m1)'(60)`=tm(2020m1)', format(%tm))
		ytitle("Probability of entering employment")
		ylabel(0(10)70)
		plotregion(margin(l=0 b=0))
		legend(rows(1) order(4 "Do not want job" 5 "Want job" 6 "Unemployed"));
	#delimit cr

	nicepdf "$basepath/output/share/transition_emp_`g'.pdf", nocrop replace
}

* Close the log file
unlaunch
