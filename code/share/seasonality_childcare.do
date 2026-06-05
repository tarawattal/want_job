* Reset settings and initialize log file
launch, path("share/seasonality_childcare")

*-------------------------------------------------------------------------------
* Description: Show the summer rise in job-wanting among prime-age women.
*-------------------------------------------------------------------------------


if "$estimate" != "0" {
	* Load a sample of prime-age women
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm month wtfinl female age youngest_child nlf wantjob wantjob_reason
	keep if female == 1 & inrange(age, 25, 54)

	* Tag women who want a job and cite family reasons
	gen byte wjchild = (wantjob == 1 & wantjob_reason == 2)

	* Duplicate observations for women with young school-aged children
	expand = 2 if inrange(youngest_child, 6, 12)
	bysort pid tm: gen k = _n

	* Measure employment, non-participation, job-wanting, and household duties rates
	gcollapse (mean) nlf wantjob wjchild (rawsum) wtfinl (first) month [pw = wtfinl], by(female k tm)
	tempfile core
	save `core'

	* Loop over sex and outcomes
	foreach k of numlist 1 2 {
		foreach yvar of varlist nlf wantjob wjchild {
			* Reload sample
			use if k == `k' using `core', clear
			tsset female tm

			* Run the specification
			quietly ivreg2 `yvar' ib5.month tm if k == `k' [aw = wtfinl], bw(27) robust small

			* Transform coefficients
			local coeflist
			forvalues m = 0/12 {
				local mm = mod(`m' + 5, 12) + 12 * (mod(`m' + 5, 12) == 0)
				local coeflist "`coeflist' (coef`m' = _b[`mm'.month])"
			}

			quietly xlincom `coeflist', post

			* Save estimates
			estimates save "$basepath/models/share/seasonality_childcare/k`k'_`yvar'.ster", replace
		}
	}
}

* Load estimates into memory
quietly estimates clear
local flist : dir "$basepath/models/share/seasonality_childcare/" files "*.ster"

foreach f of local flist {
	local fstub `=substr("`f'", 1, length("`f'") - 5)'
	quietly estimates use "$basepath/models/share/seasonality_childcare/`f'"
	quietly estimates store `fstub'
}

* Prepare coefficient labels for each month
local coeflabels `"`coeflabels'coef0 = "May" "'
local coeflabels `"`coeflabels'coef1 = "June" "'
local coeflabels `"`coeflabels'coef2 = "July" "'
local coeflabels `"`coeflabels'coef3 = "Aug." "'
local coeflabels `"`coeflabels'coef4 = "Sept." "'
local coeflabels `"`coeflabels'coef5 = "Oct." "'
local coeflabels `"`coeflabels'coef6 = "Nov." "'
local coeflabels `"`coeflabels'coef7 = "Dec." "'
local coeflabels `"`coeflabels'coef8 = "Jan." "'
local coeflabels `"`coeflabels'coef9 = "Feb." "'
local coeflabels `"`coeflabels'coef10 = "Mar." "'
local coeflabels `"`coeflabels'coef11 = "Apr." "'
local coeflabels `"`coeflabels'coef12 = "May." "'


* Plot seasonality in nonparticipation, job-wanting, and childcare citations
*-------------------------------------------------------------------------------

* Prepare background shading
clear
set obs 14
gen rlow = -1.6
gen rupp = 2.1
gen rval = _n - 0.5

* Plot estimates
foreach k of numlist 1/2 {
	if `k' == 1 local klbl "Women aged 25-54..."
	if `k' == 2 local klbl "...with a youngest child aged 6-12"

	#delimit ;
	coefplot
		(k`k'_nlf, offset(-.05) recast(connected) label("Out of labor force"))
		(k`k'_wantjob, offset(0.00) recast(connected) label("+ wants a job"))
		(k`k'_wjchild, offset(+.05) recast(connected) label("+ cites childcare/family")),
		coeflabels(`coeflabels')
		title("{bf:`klbl'}")
		xtitle("")
		xlabel(, alternate)
		ytitle("")
		yscale(range(-1.6 2.1))
		ylabel(-1.5(.5)2)
		yline(0)
		addplot(
			rarea rupp rlow rval if inrange(rval, 0.5, 5.5), color(gs12) plotregion(margin(t=0 b=0)) below ||
			scatteri 0 0.5 0 13.5, recast(line) color(black) below)
		vertical
		legend(rows(1) size(*.8))
		rescale(100);
	#delimit cr

	tempfile g`k'
	graph save "`g`k''"
}

* Create pdf file
grc1leg "`g1'" "`g2'", l1title("      Difference relative to May (p.p.)", size(*.8)) imargin(vsmall)
nicepdf "$basepath/output/share/seasonality_childcare.pdf", panels(2) nocrop replace

* Close the log file
unlaunch
