* Reset settings and initialize log file
launch, path("share/event_study")

*-------------------------------------------------------------------------------
* Description: Plot employment status as a function of event time relative to
* periods of job-wanting.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm wtfinl emp lfp nlf wantjob

	* Restrict to individuals who want a job at some point in time
	bysort pid (tm): egen ever_wj = max(wantjob)
	keep if ever_wj == 1
	drop ever_wj

	* Prepare labor statuses
	rename wantjob wj
	gen byte nwj = (nlf == 1 & wj == 0)

	* Measure employment status as a function of time relative to job-wanting
	foreach h of numlist -15/-9 -3/3 9/15 {
		local k = abs(`h')

		if `h' < 0 {
			local lh = "L`k'"
			local h_mod = "m`k'"
		}
		else {
			local lh = "F`k'"
			local h_mod = "p`k'"
		}

		* Create transition variables
		foreach d in emp lfp nwj wj {
			gen byte tr_`d'_`h_mod' = (wj == 1 & `lh'.`d' == 1) if !missing(`lh'.emp)
		}
	}

	* Restrict to periods of job-wanting
	keep if wj == 1

	* Calculate transition rates
	gcollapse tr_*_* [pw = wtfinl]
	gen i = 1
	reshape long tr_emp_ tr_lfp_ tr_nwj_ tr_wj_, i(i) j(tau) string
	rename (tr_*_) (*)
	replace tau = subinstr(tau, "m", "-", .)
	replace tau = subinstr(tau, "p", "", .)
	destring tau, replace
	keep tau emp lfp nwj wj
	sort tau

	foreach v of varlist emp lfp nwj wj {
		replace `v' = 100 * `v'
	}

	* Store plotting points
	save "$basepath/models/share/event_study/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/event_study/points.dta", clear

* Fill in the gaps
drop if tau == 0
tsset tau
tsfill

* Plot transition probabilities
foreach g in 0 1 {
	if `g' == 0 {
		local s1 "emp"
		local s1_lbl "Employment"
		local s2 "lfp"
		local s2_lbl "Labor force"
	}
	else {
		local s1 "wj"
		local s1_lbl "Want job"
		local s2 "nwj"
		local s2_lbl "Do not want job"
	}

	#delimit ;
	twoway
		(scatter `s1' tau, connect(direct) cmissing(n) color("scheme p`=1+2*`g''"))
		(scatter `s2' tau, connect(direct) cmissing(n) color("scheme p`=2+2*`g''")),
		xtitle("Months relative to NLF-WJ")
		xlabel(-15(5)15)
		xtick(-15(1)15)
		xline(0, lcolor(gs10) lpattern(solid))
		ytitle("")
		ylabel(0(10)50)
		legend(label(1 "`s1_lbl'") label(2 "`s2_lbl'"));
	#delimit cr

	tempfile g`g'
	graph save "`g`g''"
}

graph combine "`g0'" "`g1'", ycommon l1title("Transition probability (%)")
nicepdf "$basepath/output/share/event_study.pdf", panels(2) nocrop replace
