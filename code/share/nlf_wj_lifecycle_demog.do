* Reset settings and initialize log file
launch, path("share/nlf_wj_lifecycle_demog")

*-------------------------------------------------------------------------------
* Description: Plot job-wanting over the life cycle, both overall and for
* demographic subgroups.
*-------------------------------------------------------------------------------


* Prepare estimates
*-------------------------------------------------------------------------------

if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear

	* Group individuals into five-year age bins
	replace age_bin = 5 * floor(age/5) + 2.5
	label values age_bin

	* Pool individuals with high school or less
	replace educ = 2 if educ == 1

	* Compute incidence of job-wanting by demographic cell
	gcollapse (mean) wantjob (rawsum) wtfinl [pw = wtfinl], by(female age_bin educ wbho)

	* Express in percentage terms
	replace wantjob = 100 * wantjob

	* Store plotting points
	save "$basepath/models/share/nlf_wj_lifecycle_demog/points.dta", replace
}


* Prepare graphics
*-------------------------------------------------------------------------------

* Specify options common to all subsequent graphs
#delimit ;
local options0 `"
	xtitle("Age")
	xlabel(20(10)80)
	yscale(range(0 7))
	ylabel(0(1)7)
	plotregion(margin(b=0))
	"';
#delimit cr

* Specify options for one-panel graphs
local options1 `"ytitle("Percent of population")"'


* Plot the incidence of job-wanting by demographic group
*-------------------------------------------------------------------------------

* Aggregate
use "$basepath/models/share/nlf_wj_lifecycle_demog/points.dta", clear
gcollapse (mean) wantjob [pw = wtfinl], by(age_bin)

#delimit ;
twoway
	(connected wantjob age_bin),
	`options0'
	`options1';
#delimit cr

nicepdf "$basepath/output/share/nlf_wj_lifecycle_demog_agg.pdf", nocrop replace

* By sex
use "$basepath/models/share/nlf_wj_lifecycle_demog/points.dta", clear
gcollapse (mean) wantjob [pw = wtfinl], by(female age_bin)

#delimit ;
twoway
	(connected wantjob age_bin if female == 0)
	(connected wantjob age_bin if female == 1),
	`options0'
	`options1'
	legend(rows(1) label(1 "Men") label(2 "Women"));
#delimit cr

nicepdf "$basepath/output/share/nlf_wj_lifecycle_demog_bysex.pdf", nocrop replace

* By sex x education
use "$basepath/models/share/nlf_wj_lifecycle_demog/points.dta", clear
gcollapse (mean) wantjob [pw = wtfinl], by(female educ age_bin)

foreach g in 0 1 {
	if `g' == 0 local glbl "Men"
	if `g' == 1 local glbl "Women"

	#delimit ;
	twoway
		(connected wantjob age_bin if female == `g' & educ == 2)
		(connected wantjob age_bin if female == `g' & educ == 3)
		(connected wantjob age_bin if female == `g' & educ == 4),
		title("{bf:`glbl'}")
		`options0'
		ytitle("")
		legend(size(*0.8) rows(1)
			label(1 "High school or less")
			label(2 "Some college")
			label(3 "College or more"));
	#delimit cr

	tempfile g`g'
	graph save "`g`g''"
}

grc1leg "`g0'" "`g1'", l1title("Percent of population", size(*0.8))
nicepdf "$basepath/output/share/nlf_wj_lifecycle_demog_byeduc.pdf", panels(2) nocrop replace

* By sex x race
use "$basepath/models/share/nlf_wj_lifecycle_demog/points.dta", clear
gcollapse (mean) wantjob [pw = wtfinl], by(female wbho age_bin)

foreach g in 0 1 {
	if `g' == 0 local glbl "Men"
	if `g' == 1 local glbl "Women"

	#delimit ;
	twoway
		(connected wantjob age_bin if female == `g' & wbho == 1)
		(connected wantjob age_bin if female == `g' & wbho == 2)
		(connected wantjob age_bin if female == `g' & wbho == 3)
		(connected wantjob age_bin if female == `g' & wbho == 4),
		title("{bf:`glbl'}")
		`options0'
		ytitle("")
		yscale(range(0 9))
		ylabel(0(1)9)
		legend(size(*0.8) rows(2)
			label(1 "White non-Hispanic")
			label(2 "Black non-Hispanic")
			label(3 "Hispanic or Latinx")
			label(4 "Other non-Hispanic"));
	#delimit cr

	tempfile g`g'
	graph save "`g`g''"
}

grc1leg "`g0'" "`g1'", l1title("Percent of population", size(*0.8))
nicepdf "$basepath/output/share/nlf_wj_lifecycle_demog_byrace.pdf", panels(2) nocrop replace

* Close the log file
unlaunch
