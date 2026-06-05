* Reset settings and initialize log file
launch, path("share/seasonality_age")

*-------------------------------------------------------------------------------
* Description: Explore job-wanting by broad age group.
*-------------------------------------------------------------------------------


if "$estimate" != "0" {
	* Load the sample
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm year month wtfinl female age lfp wantjob

	* Distinguish broad age/sex groups
	gen byte gp = .
	replace gp = 1 if inrange(age, 16, 24)
	replace gp = 2 if inrange(age, 25, 54) & female == 0
	replace gp = 3 if inrange(age, 25, 54) & female == 1
	replace gp = 4 if inrange(age, 55, .)

	* Measure participation and job-wanting rates
	gcollapse (mean) lfp wantjob (rawsum) wtfinl (first) month [pw = wtfinl], by(gp tm)
	tsset gp tm

	* Loop over age bins
	forvalues k = 1/4 {
		* Run the specification
		quietly ivreg2 wantjob ib3.month tm if gp == `k' [aw = wtfinl], bw(27) robust small

		* Transform coefficients
		local coeflist
		forvalues m = 0/12 {
			local mm = mod(`m' + 3, 12) + 12 * (mod(`m' + 3, 12) == 0)
			local coeflist "`coeflist' (coef`m' = _b[`mm'.month])"
		}

		quietly xlincom `coeflist', post

		* Save estimates
		estimates save "$basepath/models/share/seasonality_age/k`k'.ster", replace
	}
}

* Load estimates into memory
quietly estimates clear
local flist : dir "$basepath/models/share/seasonality_age/" files "*.ster"

foreach f of local flist {
	local fstub `=substr("`f'", 1, length("`f'") - 5)'
	quietly estimates use "$basepath/models/share/seasonality_age/`f'"
	quietly estimates store `fstub'
}

* Prepare coefficient labels for each month
local coeflabels `"`coeflabels'coef0 = "Mar." "'
local coeflabels `"`coeflabels'coef1 = "Apr." "'
local coeflabels `"`coeflabels'coef2 = "May" "'
local coeflabels `"`coeflabels'coef3 = "June" "'
local coeflabels `"`coeflabels'coef4 = "July" "'
local coeflabels `"`coeflabels'coef5 = "Aug." "'
local coeflabels `"`coeflabels'coef6 = "Sept." "'
local coeflabels `"`coeflabels'coef7 = "Oct." "'
local coeflabels `"`coeflabels'coef8 = "Nov." "'
local coeflabels `"`coeflabels'coef9 = "Dec." "'
local coeflabels `"`coeflabels'coef10 ="Jan." "'
local coeflabels `"`coeflabels'coef11 ="Feb." "'
local coeflabels `"`coeflabels'coef12 = "Mar." "'


* Plot seasonality in job-wanting by age group
*-------------------------------------------------------------------------------

* Prepare background shading
clear
set obs 14
gen rlow = -1
gen rupp = 5
gen rval = _n - 0.5

* Plot estimates: school enrollment
#delimit ;
coefplot
	(k1, offset(-.075) recast(connected) label("16-24"))
	(k2, offset(-.025) recast(connected) label("25-54, men"))
	(k3, offset(+.025) recast(connected) label("25-54, women"))
	(k4, offset(+.075) recast(connected) label("55+")),
	coeflabels(`coeflabels')
	title("")
	xtitle("")
	xlabel(, alternate)
	ytitle("Difference relative to March (p.p.)")
	yscale(range(-1 3))
	ylabel(-1(1)3)
	yline(0)
	vertical
	legend(rows(1))
	rescale(100);
#delimit cr

* Create pdf file
nicepdf "$basepath/output/share/seasonality_age.pdf", nocrop replace

* Close the log file
unlaunch
