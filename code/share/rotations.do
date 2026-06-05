* Reset settings and initialize log file
launch, path("share/rotations")

*-------------------------------------------------------------------------------
* Description: Explore rotation group bias in job-wanting.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm wtfinl mish unemp wantjob nlf

	* Tag respondents present for all eight interviews
	bysort pid (tm): gen byte present = (_N == 8)
	expand = 2 if present == 1, gen(k)

	* Look at job-wanting among non-participants
	gen byte wjnon = wantjob if nlf == 1

	* Distinguish the first vs. other rotation groups
	gen byte mish1 = (mish == 1)

	* Compute rates by time period, panel balance, and rotation group
	gcollapse (mean) unemp wantjob nlf wjnon [pw = wtfinl], by(tm k mish1)
	reshape wide unemp wantjob nlf wjnon, i(tm k) j(mish1)
	rename (*0 *1) (*_other *_first)
	reshape wide *_first *_other, i(tm) j(k)
	rename (*0 *1) (*_pooled *_balanced)
	tsset tm

	* Seasonally adjust
	foreach v of varlist unemp* wantjob* nlf* wjnon* {
		* Express in percent terms
		replace `v' = 100 * `v'

		* For balanced panel, restrict to years with complete, unbroken linkages
		if regexm("`v'", "balanced") {
			local if_cond "inrange(tm, tm(1996m1), tm(2021m12))"
		}
		else {
			local if_cond "1"
		}

		* Specify outliers
		local outliers
		foreach y of numlist 2020/2023 {
			foreach m of numlist 1/12 {
				if `y' == 2020 & `m' < 3 continue
				if regexm("`v'", "balanced") & `y' >= 2022 continue
				local outliers `outliers' ao`y'm`m'
			}
		}

		* Run seasonal adjustment procedure
		x13 `v'_sa = `v' if `if_cond', outlierdates(`outliers') noremoveoutliers
		confirm variable `v'_sa
	}

	* Store plotting points
	save "$basepath/models/share/rotations/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/rotations/points.dta", clear

* Plot rates for first vs. other rotation group
foreach v in "unemp" "wantjob" {
	if "`v'" == "unemp" {
		local vlbl "Unemployment"
		local ylabel 0(2)10
		local yrange 0 10.1
		local ymax 10.1
	}
	else if "`v'" == "wantjob" {
		local vlbl "Out of labor force, wants a job"
		local ylabel 0(2)10
		local yrange 0 10.1
		local ymax 10.1
	}

	#delimit ;
	twoway
		(scatteri `ymax' `=tm(2001m03)' `ymax' `=tm(2001m11)', bcolor(gs12) recast(area))
		(scatteri `ymax' `=tm(2007m12)' `ymax' `=tm(2009m06)', bcolor(gs12) recast(area))
		(scatteri `ymax' `=tm(2020m02)' `ymax' `=tm(2020m04)', bcolor(gs12) recast(area))
		(line `v'_first_pooled_sa tm, color("scheme p1"))
		(line `v'_other_pooled_sa tm, color("scheme p2")),
		title("{bf:`vlbl'}")
		xtitle("")
		xlabel(`=tm(1995m1)'(60)`=tm(2020m1)', format(%tm))
		ytitle("")
		yscale(range(`yrange'))
		ylabel(`ylabel')
		plotregion(margin(l=0 b=0))
		legend(size(*0.8) rows(1) order(4 5)
			label(4 "First rotation group")
			label(5 "Other rotation groups"));
	#delimit cr

	tempfile `v'
	graph save "``v''"
}

grc1leg "`unemp'" "`wantjob'", l1title("Percent of population", size(*0.8))
nicepdf "$basepath/output/share/rotations.pdf", panels(2) nocrop replace

* Close the log file
unlaunch
