* Reset settings and initialize log file
launch, path("share/mismatch_demog_bars")

*-------------------------------------------------------------------------------
* Description: Show job-wanting related to matching issues by demographic group.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm wtfinl female age wbho educ wantjob_reason

	* Focus on prime-age adults
	keep if inrange(age, 25, 54)

	* Tag NLF-job-wanters who cite matching issues
	gen mismatch = 100 * (wantjob_reason == 1)

	* Collapse to group level
	gcollapse (mean) mismatch (sum) wtfinl, by(female wbho educ)

	* Compute mismatch rate
	foreach v of varlist female wbho educ {
		quietly levelsof `v', local(vlist)

		foreach k of local vlist {
			reg mismatch if `v' == `k' [aw = wtfinl]
			estimates save "$basepath/models/share/mismatch_demog_bars/`v'`k'.ster", replace
		}
	}
}

* Load estimates into memory
load_estimates, path("share/mismatch_demog_bars")

* Plot mismatch rates by group
#delimit ;
coefplot
	(female0, rename(_cons = female0) color("scheme p1") noci)
	(female1, rename(_cons = female1) color("scheme p1") noci)
	(wbho1, rename(_cons = wbho1) color("scheme p2") noci)
	(wbho2, rename(_cons = wbho2) color("scheme p2") noci)
	(wbho3, rename(_cons = wbho3) color("scheme p2") noci)
	(wbho4, rename(_cons = wbho4) color("scheme p2") noci)
	(educ1, rename(_cons = educ1) color("scheme p3") noci)
	(educ2, rename(_cons = educ2) color("scheme p3") noci)
	(educ3, rename(_cons = educ3) color("scheme p3") noci)
	(educ4, rename(_cons = educ4) color("scheme p3") noci),
	recast(bar)
	title("")
	xtitle("Wants a job, cites job prospects (pct. of pop.)")
	xscale(range(0 1))
	xlabel(0(0.2)1)
	order(female* . wbho* . educ*)
	headings(
		female0 = "{bf:Sex}"
		wbho1 = "{bf:Race and ethnicity}"
		educ1 = "{bf:Educational attainment}",
		gap(0.35) offset(-0.2))
	coeflabels(
		female0 = "Men"
		female1 = "Women"
		wbho1 = "White non-Hispanic"
		wbho2 = "Black non-Hispanic"
		wbho3 = "Hispanic or Latinx"
		wbho4 = "Other non-Hispanic"
		educ1 = "Less than high school"
		educ2 = "High school graduate"
		educ3 = "Some college"
		educ4 = "College graduate"
	)
	grid(none)
	legend(off)
	graphregion(margin(l=8))
	plotregion(margin(l=0));
#delimit cr

nicepdf "$basepath/output/share/mismatch_demog_bars.pdf", panels(1) nocrop replace

* Close the log file
unlaunch
