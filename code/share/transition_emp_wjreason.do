* Reset settings and initialize log file
launch, path("share/transition_emp_wjreason")

*-------------------------------------------------------------------------------
* Description: Plot transition rates to employment among non-participants who
* want a job by reason for non-employment.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use pid tm wtfinl linked_complete female age emp unemp nlf wantjob wantjob_reason using "$basepath/data/derived/cps_basic.dta", clear

	* Tag transitions into employment
	gen byte enter = (F12.emp == 1) if emp == 0 & !missing(F12.emp) & linked_complete == 1

	* Restrict to individuals who want a job at baseline
	keep if nlf == 1 & wantjob == 1

	* Restrict to prime-age individuals
	keep if inrange(age, 25, 54)

	* Compute transition probabilities
	gcollapse (mean) enter [pw = wtfinl], by(wantjob_reason tm)
	tsset wantjob_reason tm

	* Store plotting points
	save "$basepath/models/share/transition_emp_wjreason/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/transition_emp_wjreason/points.dta", clear

* Express in percent terms as a moving average
replace wantjob_reason = 7 if missing(wantjob_reason)
replace enter = 100 * enter
reshape wide enter, i(tm) j(wantjob_reason)
tsset tm

foreach v of varlist enter* {
	tssmooth ma `v'_ma = `v', window (5, 1, 6)
}

* Drop periods with invalid longitudinal links
keep if tm >= tm(1996m7) & tm <= tm(2022m6)

* Plot transitions to employment
#delimit ;
twoway
	(scatteri 70 `=tm(2001m03)' 70 `=tm(2001m11)', bcolor(gs12) recast(area))
	(scatteri 70 `=tm(2007m12)' 70 `=tm(2009m06)', bcolor(gs12) recast(area))
	(scatteri 70 `=tm(2020m02)' 70 `=tm(2020m04)', bcolor(gs12) recast(area))
	(line enter1_ma tm, color("scheme p1"))
	(line enter2_ma tm, color("scheme p2"))
	(line enter3_ma tm, color("scheme p3"))
	(line enter4_ma tm, color("scheme p4"))
	(line enter5_ma tm, color("scheme p5"))
	(line enter6_ma tm, color("scheme p6")),
	xtitle("")
	xlabel(`=tm(1995m1)'(60)`=tm(2020m1)', format(%tm))
	ytitle("Probability of entering employment")
	ylabel(0(10)70)
	plotregion(margin(l=0 b=0))
	legend(rows(2)
		order(4 "Job prospects" 5 "Childcare/family" 6 "In school/training"
		7 "Ill health/disability" 8 "Other" 9 "Missing/searching"));
#delimit cr

nicepdf "$basepath/output/share/transition_emp_wjreason.pdf", nocrop replace

* Close the log file
unlaunch
