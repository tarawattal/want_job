* Reset settings and initialize log file
launch, path("share/nlf_wj_lfpr_parents")

*-------------------------------------------------------------------------------
* Description: Plot job-wanting and LFPR among parents as a function of the age
* of the youngest child, overall and by sex.
*-------------------------------------------------------------------------------


* Prepare estimates
*-------------------------------------------------------------------------------

if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear

	* Restrict to prime-age parents
	keep if inrange(age, 25, 54) & children > 0

	* Estimate job-wanting and LFPR by the age of the youngest child
	foreach f in 0 1 {
		foreach v in wantjob lfp {
			quietly reghdfe `v' i.youngest_child if female == `f' [aw = wtfinl], vce(cluster pid)
			estimates save "$basepath/models/share/nlf_wj_lfpr_parents/f`f'_`v'_m1.ster", replace

			quietly reghdfe `v' i.youngest_child if female == `f' [aw = wtfinl], absorb(age) vce(cluster pid)
			estimates save "$basepath/models/share/nlf_wj_lfpr_parents/f`f'_`v'_m2.ster", replace
		}
	}
}

* Load estimates into memory
load_estimates, path("share/nlf_wj_lfpr_parents")

* Format labels
local coeflabels
forvalues i = 0/18 {
	local coeflabels `"`coeflabels' `i'.youngest_child = "`i'""'
}

* Plot estimates
foreach v in "wantjob" "lfp" {
	if "`v'" == "wantjob" local vlbl "Wants a job"
	if "`v'" == "lfp" local vlbl "In labor force"

	#delimit ;
	coefplot
		(f0_`v'_m2, label("Men"))
		(f1_`v'_m2, label("Women")),
		keep(*.youngest_child)
		baselevels
		recast(connected)
		title("{bf:`vlbl'}")
		coeflabels(`coeflabels')
		xtitle("Age of youngest child")
		xlabel(0(2)18)
		ytitle("Percentage points")
		yscale(range(0))
		ylabel(#8)
		yline(0)
		vertical
		legend(size(*0.8))
		rescale(100);
	#delimit cr

	tempfile `v'
	graph save "``v''", replace
}

grc1leg "`wantjob'" "`lfp'", imargin(small)
nicepdf "$basepath/output/share/nlf_wj_lfpr_parents.pdf", panels(2) indirect nocrop replace
