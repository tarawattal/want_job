* Reset settings and initialize log file
launch, path("share/demog_correlates")

*-------------------------------------------------------------------------------
* Description: Show demographic correlates of job-wanting.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use pid tm wtfinl female age wbho educ emp unemp nlf wantjob using "$basepath/data/derived/cps_basic.dta", clear

	* Restrict to prime-age individuals
	keep if inrange(age, 25, 54)

	* Coarsen age bins
	gen byte age_bin = .
	replace age_bin = 1 if inrange(age, 25, 34)
	replace age_bin = 2 if inrange(age, 35, 44)
	replace age_bin = 3 if inrange(age, 45, 54)

	*** 2-panel with panel 1 showing unconditional demographic coefficients and panel 2 showing conditional demographic coefficients ***
	local cov1 "female age_bin wbho educ"
	local cov2 "i.female i.age_bin i.wbho i.educ"

	* Regress job-wanting on each individual covariate
	foreach v of local cov1 {
		quietly reg wantjob ibn.`v' [pw = wtfinl], vce(cluster pid) noconstant
		estimates save "$basepath/models/share/demog_correlates/`v'.ster", replace
	}

	* Regress job-wanting on full set of demographic covariates
	quietly reg wantjob `cov2' [pw = wtfinl], vce(cluster pid)
	estimates save "$basepath/models/share/demog_correlates/correlates.ster", replace

}

* Purge any estimates in memory
estimates clear

* Get a list of .ster files in the model directory
local flist : dir "$basepath/models/share/demog_correlates/" files "*.ster"

* Load estimates into working memory
foreach f of local flist {
	local fstub `=substr("`f'", 1, length("`f'") - 5)'
	estimates use "$basepath/models/share/demog_correlates/`f'"
	estimates store `fstub'
}

#delimit ;
coefplot correlates,
	drop(_cons)
	baselevels
	headings(
		0.female = "{bf:Sex}"
		1.age_bin = "{bf:Age}"
		1.wbho = "{bf:Race/ethnicity}"
		1.educ = "{bf:Educational attainment}"
	)
	coeflabels(
		0.female = "Male"
		1.female = "Female"
		1.age_bin = "25-34"
		2.age_bin = "35-44"
		3.age_bin = "45-54"
		1.wbho = "White non-Hispanic"
		2.wbho = "Black non-Hispanic"
		3.wbho = "Hispanic or Latinx"
		4.wbho = "Other non-Hispanic"
		1.educ = "Less than high school"
		2.educ = "High school graduate"
		3.educ = "Some college"
		4.educ = "College graduate"
	)
	offset(0)
	rescale(100)
	mcolor("scheme p1")
	msymbol(circle)
	xsize(6.75)
	graphregion(margin(l=10))
	xtitle("Coefficient")
	xline(0);
#delimit cr

nicepdf "$basepath/output/share/demog_correlates.pdf", nocrop replace
