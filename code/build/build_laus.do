* Reset settings and initialize log file
launch, path("build/build_laus")

*-------------------------------------------------------------------------------
* Description: Assemble LAUS data.
*-------------------------------------------------------------------------------


* Prepare series codebook
*-------------------------------------------------------------------------------

* Load the series decoder
import delimited using "$basepath/data/raw/laus/la.series", delimiter(tab) clear

* Focus on states and counties
keep if inlist(area_type_code, "A", "F")

gen byte agg_level = .
replace agg_level = 1 if area_type_code == "A"
replace agg_level = 2 if area_type_code == "F"
label define agg_level_lbl 1 "State", replace
label define agg_level_lbl 2 "County", add
drop area_type_code

* Extract state and county FIPS codes
gen byte state_fips = real(substr(area_code, 3, 2))
gen long county_fips = real(substr(area_code, 3, 5))
assert substr(area_code, 5, 3) == "000" if agg_level == 1

* Extract FIPS names
gen fips_name = regexs(1) if regexm(series_title, ".+: (.+) \([SU]\)")
labmask state_fips if agg_level == 1, values(fips_name) lblname(state_fips_lbl)
labmask county_fips, values(fips_name) lblname(county_fips_lbl)

* Restrict to the variables we need
keep series_id agg_level state_fips county_fips measure_code seasonal
replace series_id = strtrim(series_id)

* Measure code labels
label define measure_code_lbl 3 "Unemployment rate", replace
label define measure_code_lbl 4 "Unemployment", add
label define measure_code_lbl 5 "Employment", add
label define measure_code_lbl 6 "Labor force", add
label define measure_code_lbl 7 "Employment-to-population ratio", add
label define measure_code_lbl 8 "Labor force participation rate", add
label define measure_code_lbl 9 "Civilian noninstitutional population", add
label values measure_code measure_code_lbl

* Store for merging
sort series_id
order series_id agg_level state_fips county_fips measure_code seasonal
tempfile codebook
save `codebook'


* Combine and process data
*-------------------------------------------------------------------------------

* Stack (i) s.a. state-level data, (ii) n.s.a. state-level data, (iii) county-level data
import delimited using "$basepath/data/raw/laus/la.data.3.AllStatesS", delimiter(tab) clear
tempfile state_adj
save `state_adj'

import delimited using "$basepath/data/raw/laus/la.data.2.AllStatesU", delimiter(tab) clear
tempfile state_unadj
save `state_unadj'

import delimited using "$basepath/data/raw/laus/la.data.64.County", delimiter(tab) clear
append using `state_adj'
append using `state_unadj'

* Recode missings
assert (strtrim(value) == "-") == inlist(footnote_codes, "N", "U")
replace value = "" if strtrim(value) == "-"
destring value, replace
confirm numeric variable value

* Ignore footnote codes
drop footnote_codes

* Merge in series codebook
replace series_id = strtrim(series_id)
merge m:1 series_id using `codebook', assert(3) nogenerate
drop series_id

* Verify data structure
gisid agg_level state_fips county_fips measure_code seasonal year period

* Reshape
greshape wide value, i(agg_level state_fips county_fips year period seasonal) j(measure_code)

rename value3 unemp_rate
rename value4 unemp
rename value5 emp
rename value6 lforce
rename value7 emppop
rename value8 lfprate
rename value9 pop

* Verify that reported rates agree with reported counts
assert lforce == emp + unemp
assert abs(unemp_rate - 100 * unemp/(emp + unemp)) < .1 if !missing(unemp_rate, unemp, emp)
assert abs(emppop - 100 * emp/pop) < .1 if !missing(emppop, emp, pop)
assert abs(lfprate - 100 * lforce/pop) < .1 if !missing(lfprate, lforce, pop)
drop lforce unemp_rate emppop lfprate

* Reshape again
reshape wide emp unemp pop, i(agg_level state_fips county_fips year period) j(seasonal) string
rename (*S) (*)
rename (*U) (*_n)

* Store for subsequent processing
tempfile core
save `core'


* Create state-level files at monthly and annual frequency
*-------------------------------------------------------------------------------

foreach f in "monthly" "annual" {
	* Load state-level data
	use if agg_level == 1 using `core', clear
	drop agg_level county_fips

	* Restrict to desired frequency
	if "`f'" == "monthly" {
		drop if period == "M13"
		gen int tm = ym(year, real(substr(period, 2, 2)))
		format %tm tm
		drop year period

		label variable tm "Year x month"
		local fvar tm
	}
	else if "`f'" == "annual" {
		keep if period == "M13"
		drop period

		label variable year "Year"
		local fvar year
	}

	* Label variables
	label variable state_fips "State FIPS code"
	label variable emp "Employment (seasonally adjusted)"
	label variable unemp "Unemployment (seasonally adjusted)"
	label variable pop "Civilian noninstitutional population (seasonally adjusted)"
	label variable emp_n "Employment (not seasonally adjusted)"
	label variable unemp_n "Unemployment (not seasonally adjusted)"
	label variable pop_n "Civilian noninstitutional population (not seasonally adjusted)"

	* Save to disk
	compress
	gisid state_fips `fvar'
	gsort state_fips `fvar'
	order state_fips `fvar' emp unemp pop emp_n unemp_n pop_n
	save "$basepath/data/derived/laus_state_fips_`f'.dta", replace
}


* Create county-level files at monthly and annual frequency
*-------------------------------------------------------------------------------

foreach f in "monthly" "annual" {
	* Load county-level data
	use if agg_level == 2 using `core', clear
	keep county_fips year period unemp_n emp_n

	* Restrict to desired frequency
	if "`f'" == "monthly" {
		drop if period == "M13"
		gen int tm = ym(year, real(substr(period, 2, 2)))
		format %tm tm
		drop year period

		order county_fips tm
		label variable tm "Year x month"
		local fvar tm
	}
	else if "`f'" == "annual" {
		keep if period == "M13"
		drop period

		order county_fips year
		label variable year "Year"
		local fvar year
	}

	* Compute unemployment rate
	gen urate_n = 100 * unemp_n/(emp_n + unemp_n)

	* Label variables
	label variable county_fips "County FIPS code"
	label variable emp_n "Employment (n.s.a.)"
	label variable unemp_n "Unemployment (n.s.a.)"
	label variable urate_n "Unemployment rate (n.s.a.)"

	* Save to disk
	compress
	gisid county_fips `fvar'
	gsort county_fips `fvar'
	order county_fips `fvar' emp_n unemp_n urate_n
	save "$basepath/data/derived/laus_county_fips_`f'.dta", replace
}

* Close the log file
unlaunch
