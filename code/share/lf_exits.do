* Reset settings and initialize log file
launch, path("share/lf_exits")

*-------------------------------------------------------------------------------
* Description: Examine job-wanting among new labor force exiters.
*-------------------------------------------------------------------------------


if "$estimate" == "1" {
	* Load CPS data
	use "$basepath/data/derived/cps_basic.dta", clear
	keep pid tm mish wtfinl linked_complete female age emp unemp nlf absent ftemp ptemp wantjob wantjob_reason whyunemp

	* Focus on prime-age individuals
	keep if inrange(age, 25, 54)

	* Retain longitudinally consistent individuals
	keep if linked_complete == 1

	* Identify labor force exits
	gen byte UN = (L.unemp == 1 & nlf == 1)
	gen byte EN = (L.emp == 1 & nlf == 1)
	gen byte UN1 = (L.unemp == 1 & inlist(L.whyunemp, 1, 2, 3, 4) & nlf == 1)
	gen byte UN2 = (L.unemp == 1 & inlist(L.whyunemp, 5, 6) & nlf == 1)

	* Partition individuals into a set of statuses
	gen byte status = .
	replace status = 1 if nlf == 1 & wantjob == 1 & wantjob_reason == 1
	replace status = 2 if nlf == 1 & wantjob == 1 & wantjob_reason != 1
	replace status = 3 if nlf == 1 & wantjob == 0
	replace status = 4 if unemp == 1
	replace status = 5 if absent == 1 | ptemp == 1
	replace status = 6 if ftemp == 1
	assert !missing(status)

	label define status_lbl 1 "Wants a job, job prospects", replace
	label define status_lbl 2 "Wants a job, other reason", add
	label define status_lbl 3 "NLF, doesn't want a job", add
	label define status_lbl 4 "Unemployed", add
	label define status_lbl 5 "Employed, part-time or absent", add
	label define status_lbl 6 "Employed, full-time", add
	label values status status_lbl

	* Clean up
	keep pid tm wtfinl UN EN UN1 UN2 status
	tempfile core
	save `core'

	foreach g in UN EN UN1 UN2 {
		* Create a panel for each baseline labor force exit
		use `core', clear
		bysort pid (tm): egen tot_`g' = total(`g')
		bysort pid (tm): gen sum_`g' = sum(`g')
		expand = tot_`g'
		bysort pid tm: gen k = _n
		keep if sum_`g' == k
		bysort pid k (tm): assert `g'[1] == 1

		* Calculate event time relative to the baseline exit
		bysort pid k (tm): gen byte tau = tm - tm[1]
		bysort pid k (tm): replace wtfinl = wtfinl[1]

		* Store for merging
		gen flow = "`g'"
		keep flow pid k wtfinl tau status
		order flow pid k wtfinl tau status
		tempfile g`g'
		save `g`g'', replace
	}

	* Stack transition datasets
	clear
	append using `gUN'
	append using `gEN'
	append using `gUN1'
	append using `gUN2'

	* Aggregate across individuals
	bysort flow tau: egen totwt = total(wtfinl)
	bysort flow tau status: egen statuswt = total(wtfinl)
	gen share = 100 * statuswt/totwt
	gcollapse (mean) share, by(flow tau status)
	reshape wide share, i(flow tau) j(status)

	* Store plotting points
	save "$basepath/models/share/lf_exits/points.dta", replace
}

* Load plotting points
use "$basepath/models/share/lf_exits/points.dta", clear

replace share4 = 0 if missing(share4)
replace share5 = 0 if missing(share5)
replace share6 = 0 if missing(share6)

gen z0 = 0
forvalues k = 1/6 {
	gen z`k' = z`=`k' - 1' + share`k'
}

foreach i in 1 2 {
	if `i' == 1 {
		local fname "u_vs_e"
		local f1 "UN"
		local f2 "EN"
		local l1 "{bf:U {&rarr} N}"
		local l2 "{bf:E {&rarr} N}"
	}
	else if `i' == 2 {
		local fname "types_of_u"
		local f1 "UN1"
		local f2 "UN2"
		local l1 "{bf:Unemp. job loser/leaver {&rarr} N}"
		local l2 "{bf:Unemp. (re)entrant {&rarr} N}"
	}

	foreach j in 1 2 {
		#delimit ;
		twoway
			(rbar z1 z0 tau if flow == "`f`j''", lcolor(black) lwidth(vthin) fcolor(navy))
			(rbar z2 z1 tau if flow == "`f`j''", lcolor(black) lwidth(vthin) fcolor(navy*0.7))
			(rbar z3 z2 tau if flow == "`f`j''", lcolor(black) lwidth(vthin) fcolor(navy*0.4))
			(rbar z4 z3 tau if flow == "`f`j''", lcolor(black) lwidth(vthin) fcolor(orange))
			(rbar z5 z4 tau if flow == "`f`j''", lcolor(black) lwidth(vthin) fcolor(green*0.5))
			(rbar z6 z5 tau if flow == "`f`j''", lcolor(black) lwidth(vthin) fcolor(green)),
			title("`l`j''")
			xtitle("Months since labor force exit")
			xlabel(0 1 2 9(1)14)
			ytitle("Percent of population")
			yscale(range(0 100))
			ylabel(0(20)100)
			plotregion(margin(l=0 b=0))
			legend(size(*0.8) rows(2)
				label(1 "Want a job, job prospects")
				label(2 "Want a job, other reason")
				label(3 "NLF, doesn't want a job")
				label(4 "Unemployed")
				label(5 "Employed, absent or part-time")
				label(6 "Employed, full-time"));
		#delimit cr

		tempfile g`j'
		graph save "`g`j''"
	}

	grc1leg "`g1'" "`g2'"
	nicepdf "$basepath/output/share/lf_exits_`fname'.pdf", nocrop replace
}
