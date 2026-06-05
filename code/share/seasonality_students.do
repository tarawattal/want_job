* Reset settings and initialize log file
launch, path("share/seasonality_students")

*-------------------------------------------------------------------------------
* Description: Explore job-wanting among young adults.
*-------------------------------------------------------------------------------


if "$estimate" != "0" {
	* Load a sample of young adults
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm year month wtfinl female age school_status emp unemp lfp wantjob wantjob_reason whynilf
	keep if inrange(age, 16, 24)

	* School enrollment
	gen byte high = (school_status == 1)
	gen byte coll = (school_status == 2)
	gen byte schl = (high + coll)

	* Measure enrollment and labor force rates
	gcollapse (mean) high coll schl emp lfp wantjob (rawsum) wtfinl (first) month [pw = wtfinl], by(tm)
	tsset tm

	* Loop over outcomes
	foreach yvar of varlist high coll schl emp lfp wantjob {
		* Run the specification
		quietly ivreg2 `yvar' ib3.month tm [aw = wtfinl], bw(27) robust small

		* Transform coefficients
		local coeflist
		forvalues m = 0/12 {
			local mm = mod(`m' + 3, 12) + 12 * (mod(`m' + 3, 12) == 0)
			local coeflist "`coeflist' (coef`m' = _b[`mm'.month])"
		}

		quietly xlincom `coeflist', post

		* Save estimates
		estimates save "$basepath/models/share/seasonality_students/`yvar'.ster", replace
	}
}

* Load estimates into memory
quietly estimates clear
local flist : dir "$basepath/models/share/seasonality_students/" files "*.ster"

foreach f of local flist {
	local fstub `=substr("`f'", 1, length("`f'") - 5)'
	quietly estimates use "$basepath/models/share/seasonality_students/`f'"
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


* Plot seasonality in nonparticipation, job-wanting, and childcare citations
*-------------------------------------------------------------------------------

* Prepare background shading
clear
set obs 14
gen rlow = -35
gen rupp = 5
gen rval = _n - 0.5

* Plot estimates: school enrollment
#delimit ;
coefplot
	(high, offset(-.05) recast(connected) label("In high school"))
	(coll, offset(0.00) recast(connected) label("In college"))
	(schl, offset(+.05) recast(connected) label("In school")),
	coeflabels(`coeflabels')
	title("{bf:School enrollment}")
	xtitle("")
	xlabel(, alternate)
	ytitle("")
	yscale(range(-35 5))
	ylabel(-35(5)5)
	yline(0)
	addplot(
		rarea rupp rlow rval if inrange(rval, 0.5, 5.5), color(gs12) plotregion(margin(t=0 b=0)) below ||
		scatteri 0 0.5 0 13.5, recast(line) color(black) below)
	vertical
	legend(rows(1))
	rescale(100);
#delimit cr

tempfile g1
graph save "`g1'"

* Plot estimates: labor force behavior
replace rlow = -2
replace rupp = 10

#delimit ;
coefplot
	(wantjob, offset(-.05) recast(connected) label("Wants a job"))
	(lfp, offset(0.00) recast(connected) label("In labor force"))
	(emp, offset(0.05) recast(connected) label("Employed")),
	coeflabels(`coeflabels')
	title("{bf:Labor market status}")
	xtitle("")
	xlabel(, alternate)
	ytitle("")
	yscale(range(-2 10))
	ylabel(-2(2)10)
	yline(0)
	addplot(
		rarea rupp rlow rval if inrange(rval, 0.5, 5.5), color(gs12) plotregion(margin(t=0 b=0)) below ||
		scatteri 0 0.5 0 13.5, recast(line) color(black) below)
	vertical
	legend(rows(1))
	rescale(100);
#delimit cr

tempfile g2
graph save "`g2'"

* Create pdf file
graph combine "`g1'" "`g2'", l1title("      Difference relative to March (p.p.)", size(*.8)) imargin(vsmall)
nicepdf "$basepath/output/share/seasonality_students.pdf", panels(2) nocrop replace

* Close the log file
unlaunch
