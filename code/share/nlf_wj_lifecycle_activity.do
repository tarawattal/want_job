* Reset settings and initialize log file
launch, path("share/nlf_wj_lifecycle_activity")

*-------------------------------------------------------------------------------
* Description: Show the share of men and women in different age ranges who are
* NLF-want job, and decompose this share by major activity while NLF.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear

	* Recode missing activities as "other"
	replace whynilf = 5 if nlf == 1 & missing(whynilf)

	* Calculate the share of individuals who are NLF-WJ engaged in each activity
	foreach k of numlist 1/5 {
		gen byte nlf`k' = 100 * (wantjob == 1 & whynilf == `k')
	}

	gcollapse (mean) nlf? [pw = wtfinl], by(female age)

	* Reorganize categories (other, retired, disabled/ill, caretaking, school)
	rename (nlf1 nlf2 nlf3 nlf4 nlf5) (nlf2 nlf3 nlf5 nlf4 nlf1)
	order female age nlf1 nlf2 nlf3 nlf4 nlf5

	* Store plotting points
	save "$basepath/models/share/nlf_wj_lifecycle_activity/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/nlf_wj_lifecycle_activity/points.dta", clear

* Plot the incidence of job-wanting by sex and age
foreach g in "m" "f" {
	if "`g'" == "m" {
		local glbl "Men"
		local gval 0
	}
	else if "`g'" == "f" {
		local glbl "Women"
		local gval 1
	}

	* Cumulate coefficients for stacked representation
	capture drop cumul*
	gen cumul6 = 0

	forvalues k = 5(-1)1 {
		gen cumul`k' = nlf`k' + cumul`=`k' + 1' if female == `gval'
	}

	#delimit ;
	twoway
		(area cumul1 age)
		(area cumul2 age)
		(area cumul3 age)
		(area cumul4 age)
		(area cumul5 age),
		title("{bf:`glbl'}")
		xtitle("Age")
		xlabel(20(10)70 80 "80+")
		plotregion(margin(l=0 b=0))
		legend(size(*0.8) rows(1) order(5 4 3 2 1) label(1 "Other") label(2 "Retired") label(3 "Disabled/ill") label(4 "Caretaking") label(5 "School"));
	#delimit cr

	tempfile g`g'
	graph save "`g`g''"
}

* Combine panels
grc1leg "`gm'" "`gf'", imargin(small) ycommon l1title("Percent of population", size(*0.8))

* Save graph
nicepdf "$basepath/output/share/nlf_wj_lifecycle_activity.pdf", panels(2) nocrop replace

* Close the log file
unlaunch
