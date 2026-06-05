* Reset settings and initialize log file
launch, path("share/nlf_wj")

*-------------------------------------------------------------------------------
* Description: Plot non-participants who want a job as a share of the population
* as a function of calendar time.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear

	* Compute NLF-WJ as a share of the population
	gcollapse (mean) wantjob discouraged marginal (mean) unemp lfp [pw = wtfinl], by(tm)

	* Partition NLF-WJ into three categories
	gen othmarg = marginal - discouraged
	gen othnonm = wantjob - marginal
	rename discouraged discour

	* Compute measures of slack
	gen urate1 = 100 * unemp/lfp
	gen urate2 = 100 * (unemp + wantjob)/(lfp + wantjob)

	* Express in percentage terms
	replace wantjob = 100 * wantjob
	replace discour = 100 * discour
	replace othmarg = 100 * othmarg
	replace othnonm = 100 * othnonm

	* Seasonally adjust
	local outliers
	foreach y of numlist 2020/2023 {
		foreach m of numlist 1/12 {
			if `y' == 2020 & `m' < 3 continue
			local outliers `outliers' ao`y'm`m'
		}
	}

	tsset tm

	foreach v in wantjob discour othmarg othnonm urate1 urate2 {
		x13 `v'_sa = `v', outlierdates(`outliers') noremoveoutliers
	}

	* Compute the sum of the components
	gen wantjob_sa_sum = discour_sa + othmarg_sa + othnonm_sa

	* Store plotting points
	save "$basepath/models/share/nlf_wj/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/nlf_wj/points.dta", clear

* Plot the incidence of job-wanting
#delimit ;
twoway
	(scatteri 5 `=tm(2001m03)' 5 `=tm(2001m11)', bcolor(gs12) recast(area))
	(scatteri 5 `=tm(2007m12)' 5 `=tm(2009m06)', bcolor(gs12) recast(area))
	(scatteri 5 `=tm(2020m02)' 5 `=tm(2020m04)', bcolor(gs12) recast(area))
	(line wantjob_sa tm, color("scheme p1")),
	xtitle("")
	xlabel(`=tm(1995m1)'(60)`=tm(2020m1)', format(%tm))
	ytitle("Percent of population")
	ylabel(0(1)5)
	plotregion(margin(l=0 b=0))
	legend(off);
#delimit cr

nicepdf "$basepath/output/share/nlf_wj_total.pdf", nocrop replace

* Decompose job-wanting into its components
gen b0 = 0
gen b1 = discour_sa
gen b2 = discour_sa + othmarg_sa
gen b3 = discour_sa + othmarg_sa + othnonm_sa

#delimit ;
twoway
	(scatteri 5 `=tm(2001m03)' 5 `=tm(2001m11)', bcolor(gs12) recast(area))
	(scatteri 5 `=tm(2007m12)' 5 `=tm(2009m06)', bcolor(gs12) recast(area))
	(scatteri 5 `=tm(2020m02)' 5 `=tm(2020m04)', bcolor(gs12) recast(area))
	(rbar b0 b1 tm, color("scheme p1"))
	(rbar b1 b2 tm, color("scheme p2"))
	(rbar b2 b3 tm, color("scheme p3"))
	(line b3 tm, color(black)),
	xtitle("")
	xlabel(`=tm(1995m1)'(60)`=tm(2020m1)', format(%tm))
	ytitle("Percent of population")
	ylabel(0(1)5)
	plotregion(margin(l=0 b=0))
	legend(rows(1) order(4 5 6) label(4 "Discouraged") label(5 "Other marginal") label(6 "Non-marginal"));
#delimit cr

nicepdf "$basepath/output/share/nlf_wj_decomp.pdf", nocrop replace

* Plot the unemployment rate alongside an alternative rate that treats job-wanters as unemployed
#delimit ;
twoway
	(scatteri 21 `=tm(2001m03)' 21 `=tm(2001m11)', bcolor(gs12) recast(area))
	(scatteri 21 `=tm(2007m12)' 21 `=tm(2009m06)', bcolor(gs12) recast(area))
	(scatteri 21 `=tm(2020m02)' 21 `=tm(2020m04)', bcolor(gs12) recast(area))
	(line urate1_sa tm, color("scheme p1"))
	(line urate2_sa tm, color("scheme p2")),
	xtitle("")
	xlabel(`=tm(1995m1)'(60)`=tm(2020m1)', format(%tm))
	ytitle("Percent of relevant labor force")
	yscale(range(0 21))
	ylabel(0(5)20)
	plotregion(margin(l=0 b=0))
	legend(order(4 5) label(4 "Unemployment rate") label(5 "Unemployment + job-wanting rate"));
#delimit cr

nicepdf "$basepath/output/share/nlf_wj_unemp.pdf", nocrop replace

* Close the log file
unlaunch
