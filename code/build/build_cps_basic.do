* Reset settings and initialize log file
launch, path("build/build_cps_basic")

*-------------------------------------------------------------------------------
* Description: Assemble basic CPS monthly files.
*-------------------------------------------------------------------------------


* Create a small version of the source file
capture confirm file "$basepath/data/derived/cps_small.dta.gz"

if _rc != 0 {
	#delimit ;
	gzuse
		cpsid cpsidp year month pernum mish wtfinl lnkfw1mwt relate lfproxy
		sex age educ marst statefip race hispan vetstat citizen nativity metro
		sploc momloc poploc momloc2 poploc2
		empstat classwkr wkstat occ1990 ind1990 uhrsworkt ahrsworkt durunemp
		whyunemp whyabsnt whyptlwk wnlook wrkoffer nilfact schlcoll
		earnwt earnweek paidhour hourwage faminc
		uh_nlfwant_b1 uh_dscwk_b2 uh_intend_b2
		using "$basepath/data/raw/cps_00042.dta.gz", clear;
	#delimit cr

	keep if mod(cpsid, 31) == 0
	gzsave "$basepath/data/derived/cps_small.dta.gz", replace
}

local source "$basepath/data/raw/cps_00042.dta.gz"


* Prepare value labels for state FIPS codes
*-------------------------------------------------------------------------------

use "$basepath/data/derived/state_fips.dta", clear
labmask state_fips, values(state_name) lblname(state_fips_lbl)
tempfile state_fips_lbl
label save state_fips_lbl using `state_fips_lbl'


* Prepare PCE deflator
*-------------------------------------------------------------------------------

* Load the PCE price index
freduse PCEPI, clear
rename PCEPI pce

* Format date
gen int year = real(substr(date, 1, 4))
gen byte month = real(substr(date, 6, 2))
gen int tm = ym(year, month)
format tm %tm

* Reindex price deflator to Dec. 2023
sort tm
recast double pce
replace pce = pce/pce[_N]
assert pce == 1 if _n == _N
keep tm pce

* Label variables
label variable tm  "Year/month"
label variable pce "PCE index"

* Save to disk
compress
save "$basepath/data/derived/pce.dta", replace


* Use BLS rules to calculate number of weeks elapsed between CPS reference weeks
*-------------------------------------------------------------------------------

* Populate months (and the month prior) that fall within our sample period
clear
set obs `=12 * (2023 - 1994 + 1) + 1'
gen int tm = ym(1993, 12) + _n - 1
format %tm tm

* Extract month and year
gen byte month = month(dofm(tm))
gen int year = year(dofm(tm))

* In most months, the reference week is the week containing the 12th of the month
gen int twelfth_of_month = mdy(month, 12, year)
gen int ref_date = twelfth_of_month + 6 - dow(twelfth_of_month)
format ref_date %td

* Calculate the date of Thanksgiving (fourth Thursday in the month)
gen int first_of_month = mdy(month, 1, year)
gen byte first_thursday = mod(4 - dow(first_of_month), 7) + 1
gen byte thanksgiving = first_thursday + 21
assert inrange(thanksgiving, 22, 28)

* For November, shift 1 week earlier if Thanksgiving falls amid the week containing the 19th
replace ref_date = ref_date - 7 if month == 11 & inlist(thanksgiving, 22, 23)

* For December, shift 1 week earlier if the week containing the 5th falls fully within December
gen int fifth_of_month = mdy(month, 5, year)
replace ref_date = ref_date - 7 if month == 12 & inrange(dow(fifth_of_month), 0, 4)

* Keep a mapping between CPS months and reference dates
keep tm ref_date

* Record the number of weeks elapsed since the previous reference week
sort tm
assert mod(ref_date - ref_date[_n - 1], 7) == 0 if _n > 1
gen byte weeks = round((ref_date - ref_date[_n - 1])/7)

* Drop the first observation
assert _n == 1 if missing(weeks)
drop if missing(weeks)

* Store for merging
keep tm weeks
tempfile weeks
save `weeks'


* Construct dataset of children
*-------------------------------------------------------------------------------

* Load select data on residents under 18
gzuse cpsid cpsidp pernum year month sex age relate momloc poploc momloc2 poploc2 if age < 18 using "`source'", clear

* Rename household/person identifiers
rename cpsid hid
rename cpsidp pid

* Extract calendar year/month
gen int tm = ym(year, month)
format tm %tm

capture label drop month_lbl
forvalues m = 1/12 {
	local mlbl: word `m' of `=c(Months)'
	label define month_lbl `m' "`mlbl'", add
}
label values month month_lbl

* Verify data structure
gisid hid pernum tm

* Recode sex
gen byte female = (sex == 2) if inlist(sex, 1, 2)

* Rename relationship to household head
label copy RELATE relate_lbl
label values relate relate_lbl

* Restrict to desired variables
keep hid pid pernum tm female age relate momloc poploc momloc2 poploc2
order hid pid pernum tm female age relate momloc poploc momloc2 poploc2

* Label variables
label variable hid      "CPS ID, household record"
label variable pid      "CPS ID, person record"
label variable pernum   "Person number in sample unit"
label variable tm       "Year/month"
label variable female   "Female"
label variable age      "Age"
label variable relate   "Relationship to household head"
label variable momloc   "Person number of first mother"
label variable poploc   "Person number of first father"
label variable momloc2  "Person number of second mother"
label variable poploc2  "Person number of second father"

* Drop extraneous value label
label values age

* Save the data
sort hid pernum tm
quietly compress
gzsave "$basepath/data/derived/cps_basic_children.dta.gz", replace


* Prepare data on presence of children in the household
*-------------------------------------------------------------------------------

* Compute the number and ages of own children under 18 in the household
gzuse hid pernum tm age momloc poploc momloc2 poploc2 using "$basepath/data/derived/cps_basic_children.dta.gz", clear
rename pernum child_pernum

* Verify that second mother/father links can be populated only if primary links are populated
assert momloc2 == 0 if momloc == 0
assert poploc2 == 0 if poploc == 0

* Switch to one observation per child x parent
rename momloc parent_pernum1
rename poploc parent_pernum2
rename momloc2 parent_pernum3
rename poploc2 parent_pernum4
reshape long parent_pernum, i(hid child_pernum tm) j(parent_type)

* Drop vacuous parent linkages
drop if parent_pernum == 0

* Verify that a given parent is never listed as both a mother and a father
bysort hid parent_pernum tm: assert parent_type == parent_type[1]
drop parent_type

* For each parent, count the number of children and the age of the youngest child
rename parent_pernum pernum
gcollapse (count) children = child_pernum (min) youngest_child = age, by(hid pernum tm) sumcheck
compress

* Store for merging
tempfile children
save `children'


* Construct dataset of adults
*-------------------------------------------------------------------------------

* Reload source data
gzuse `source', clear

* Drop individuals not in the civilian employment universe
drop if inlist(empstat, 0, 1)
assert age >= 15

* Restrict to the working-age population
keep if age >= 16

* Verify that everyone has valid personal and household identifiers
assert !missing(cpsidp) & cpsidp != 0
assert !missing(cpsid)  & cpsid  != 0



* Process technical variables
*-------------------------------------------------------------------------------

* Rename household/person identifiers
rename cpsid hid
rename cpsidp pid

* Extract calendar year/month
gen int tm = ym(year, month)
format tm %tm

* Verify data structure
gisid pid tm

* Save a dataset of unharmonized variables
compress
order pid tm
savesome pid tm uh_* using "$basepath/data/derived/cps_unharmonized.dta", replace

* Process month-in-survey
label values mish

* Process relationship to household head
label copy RELATE relate_lbl
label values relate relate_lbl

* Process proxy status (coding missings as proxies)
gen byte proxy = inlist(lfproxy, 2, 9)

* Compress weights to save storage space
recast float wtfinl, force
recast float lnkfw1mwt, force
recast float earnwt, force

* Set panel structure
tsset pid tm

* Specify technical variables
local idvars "pid hid tm year month pernum mish wtfinl lnkfw1mwt relate proxy"


* Process demographic variables
*-------------------------------------------------------------------------------

* Recode sex
assert inlist(sex, 1, 2)
gen byte female = (sex == 2)

* Topcode age at 80 (used as a topcode starting in 2002)
assert inrange(age, 0, 99)
recode age (80/99 = 80)
label values age age_lbl

forvalues k = 0/80 {
	if `k' == 0 {
		label define age_lbl `k' "Under 1 year", replace
	}
	else if `k' > 0 & `k' < 80 {
		label define age_lbl `k' "`k'", add
	}
	else if `k' == 80 {
		label define age_lbl `k' "80 or above", add
	}
}

* Create five-year age bins
gen byte age_bin = floor(age/5) - 2
label define age_bin_lbl 1 "16-19", replace
label define age_bin_lbl 2 "20-24", add
label define age_bin_lbl 3 "25-29", add
label define age_bin_lbl 4 "30-34", add
label define age_bin_lbl 5 "35-39", add
label define age_bin_lbl 6 "40-44", add
label define age_bin_lbl 7 "45-49", add
label define age_bin_lbl 8 "50-54", add
label define age_bin_lbl 9 "55-59", add
label define age_bin_lbl 10 "60-64", add
label define age_bin_lbl 11 "65-69", add
label define age_bin_lbl 12 "70-74", add
label define age_bin_lbl 13 "75-79", add
label define age_bin_lbl 14 "80+", add
label values age_bin age_bin_lbl

* Recode race and ethnicity
recode race (999 = .) (100 = 1) (200 = 2) (300/830 = 4), gen(wbho)
replace wbho = 3 if inrange(hispan, 100, 500)
label define wbho_lbl 1 "White non-Hispanic", replace
label define wbho_lbl 2 "Black non-Hispanic", add
label define wbho_lbl 3 "Hispanic or Latinx", add
label define wbho_lbl 4 "Other", add
label values wbho wbho_lbl

* Distinguish four levels of educational attainment
recode educ (0/1 999 = .) (2/60 = 1) (70/73 = 2) (80/100 = 3) (110/125 = 4)
label define educ_lbl 1 "Less than high school", replace
label define educ_lbl 2 "High school degree", add
label define educ_lbl 3 "Some college", add
label define educ_lbl 4 "College degree or higher", add
label values educ educ_lbl

* Tag married individuals and the subset whose spouse is present
gen byte married        = (marst == 1 | marst == 2)
gen byte spouse_present = (marst == 2)

* Incorporate state FIPS codes
rename statefip state_fips
assert inrange(state_fips, 1, 56)
quietly do `state_fips_lbl'
label values state_fips state_fips_lbl

* Recode enrollment in school or college
gen byte school_status = .
replace school_status = 1 if inlist(schlcoll, 1, 2)
replace school_status = 2 if inlist(schlcoll, 3, 4)
replace school_status = 3 if schlcoll == 5

label define school_status_lbl 1 "In high school", replace
label define school_status_lbl 2 "In college/university", add
label define school_status_lbl 3 "Not in high school or college", add
label values school_status school_status_lbl

* Harmonize metro status across years
recode metro (0 9 = .) (1 = 0) (2/4 = 1)
label values metro

* Specify demographic variables
local demvars "female age age_bin wbho educ married spouse_present sploc state_fips school_status metro"


* Validate longitudinal links
*-------------------------------------------------------------------------------

* Store a copy of the data in memory
tempfile core
save `core'

* Retain only the variables needed to validate links
keep pid tm mish sex wbho age

* Validate longitudinal links on a month-to-month basis
tempvar sex_mismatch wbho_mismatch age_mismatch sum_mismatches
gen byte `sex_mismatch' = (sex != L.sex) if tm == L.tm + 1
gen byte `wbho_mismatch' = (wbho != L.wbho) if tm == L.tm + 1
gen byte `age_mismatch' = abs(age - L.age) > 2 if tm == L.tm + 1
gen byte linked_monthly = (`sex_mismatch' == 0 & `wbho_mismatch' == 0 & `age_mismatch' == 0)
drop `sex_mismatch' `wbho_mismatch' `age_mismatch'

* Validate longitudinal links for all observations
tempvar sex_mismatch wbho_mismatch age_mismatch sum_mismatches
bysort pid (tm): gen byte `sex_mismatch' = (sex != sex[1])
bysort pid (tm): gen byte `wbho_mismatch' = (wbho != wbho[1])
bysort pid (age): gen byte `age_mismatch' = (age > age[1] + 2)
bysort pid (tm): gen byte `sum_mismatches' = sum(`sex_mismatch' + `wbho_mismatch' + `age_mismatch')
bysort pid (tm): gen byte linked_complete = (`sum_mismatches'[_N] == 0)
drop `sex_mismatch' `wbho_mismatch' `age_mismatch' `sum_mismatches'

* Verify that those linkable across all observations are also linkable month-to-month
assert linked_complete <= linked_monthly if tm == L.tm + 1

* Store linkability variables for later merging
local linkvars "linked_monthly linked_complete"
keep pid tm `linkvars'
tempfile linkability
save `linkability'

* Reload dataset
use `core', clear


* Process employment variables
*-------------------------------------------------------------------------------

* Extract employment, unemployment, and non-participation
gen byte emp   = inlist(empstat, 10, 12)
gen byte unemp = inlist(empstat, 20, 21, 22)
gen byte nlf   = inlist(empstat, 30, 31, 32, 33, 34, 35, 36)
assert emp + unemp + nlf == 1

* Record labor force participation
gen byte lfp = 1 - nlf

* Extract part-time/full-time/not-at-work status (correcting one anomaly)
gen byte ftemp  = (empstat != 12) & inlist(wkstat, 10, 11, 14, 15)
gen byte ptemp  = (empstat != 12) & inlist(wkstat, 12, 20, 21, 22, 40, 41)
gen byte absent = (empstat == 12)
replace ptemp = 1 if pid == 19940501210002 & tm == tm(1994m7)
assert absent == 1 if inlist(wkstat, 13, 42)
assert ftemp + ptemp + absent == emp

* Tag self-employed workers
assert !missing(classwkr) & !inlist(classwkr, 0, 99) if emp == 1
gen byte selfemp = inlist(classwkr, 10, 13, 14) if emp == 1
assert missing(selfemp) == (emp == 0)

* Process actual hours worked last week
assert !missing(ahrsworkt)
assert (emp == 0 | absent == 1) == (ahrsworkt == 999)
replace ahrsworkt = 0 if ahrsworkt == 999
replace ahrsworkt = min(ahrsworkt, 168)
rename ahrsworkt hours

* Distinguish reasons for part-time employment
gen ptemp_reason = .
replace ptemp_reason = 1 if inlist(wkstat, 12, 41)
replace ptemp_reason = 2 if inlist(wkstat, 21, 22)
label define ptemp_reason_lbl 1 "Part-time for non-economic reasons", replace
label define ptemp_reason_lbl 2 "Part-time for economic reasons", add
label values ptemp_reason ptemp_reason_lbl

* Extract major activity while out of the labor force
assert inlist(empstat, 32, 34, 36) if nlf == 1
gen byte whynilf = .
replace whynilf = 1 if empstat == 36
replace whynilf = 2 if (empstat == 32 | (empstat == 34 & inlist(nilfact, 1, 2)))
replace whynilf = 3 if empstat == 34 & nilfact == 3
replace whynilf = 4 if empstat == 34 & nilfact == 4
replace whynilf = 5 if empstat == 34 & nilfact == 6
assert nlf == 0 | nilfact == 99 if missing(whynilf)

label define whynilf_lbl 1 "Retired", replace
label define whynilf_lbl 2 "Disabled, ill, or unable to work", add
label define whynilf_lbl 3 "In school", add
label define whynilf_lbl 4 "Taking care of house or family", add
label define whynilf_lbl 5 "Something else/other", add
label values whynilf whynilf_lbl

* Tag groups of nonparticipants who want a job
gen byte wantjob = (uh_nlfwant_b1 == 1)
gen byte marginal = inlist(uh_dscwk_b2, 1, 2)
gen byte discouraged = (uh_dscwk_b2 == 1)
assert wantjob == 1 if marginal == 1

* Reason someone who wants a job is not looking for work
gen wantjob_reason = .
replace wantjob_reason = 1 if wantjob == 1 & inlist(wnlook, 1, 2, 3, 4, 5)
replace wantjob_reason = 2 if wantjob == 1 & inlist(wnlook, 6, 7)
replace wantjob_reason = 3 if wantjob == 1 & inlist(wnlook, 8)
replace wantjob_reason = 4 if wantjob == 1 & inlist(wnlook, 9)
replace wantjob_reason = 5 if wantjob == 1 & inlist(wnlook, 10, 11, 12)
replace wantjob_reason = 6 if wantjob == 1 & inlist(wnlook, 997, 999)
assert !missing(wantjob_reason) if wantjob == 1

label define wantjob_reason_lbl 1 "Matching issue (expertise, availability, education)", replace
label define wantjob_reason_lbl 2 "Childcare/family", add
label define wantjob_reason_lbl 3 "In school or other training", add
label define wantjob_reason_lbl 4 "Ill health or physical disability", add
label define wantjob_reason_lbl 5 "Other reason", add
label define wantjob_reason_lbl 6 "Missing reason", add
label values wantjob_reason wantjob_reason_lbl

* Recode as missing if values are not in the universe (niu) or didn't answer
recode whyunemp (0 = .)
recode whyabsnt (0 = .)
recode whyptlwk (0/1 = .)
recode ind1990 (0 = .)
recode occ1990 (999 = .)

* Retain IPUMS value labels for select variables
label copy UHRSWORKT uhrsworkt_lbl
label copy OCC1990 occ1990_lbl
label copy IND1990 ind1990_lbl
label values uhrsworkt uhrsworkt_lbl
label values occ1990 occ1990_lbl
label values ind1990 ind1990_lbl

* Specify employment variables
local empvars "emp unemp nlf lfp ftemp ptemp absent empstat wkstat selfemp occ1990 ind1990 hours wantjob marginal discouraged wantjob_reason whyunemp whynilf whyabsnt whyptlwk wnlook"

* Retain IPUMS value labels for select variables
label copy EMPSTAT empstat_lbl
label copy WKSTAT wkstat_lbl
label copy WHYUNEMP whyunemp_lbl
label copy WHYABSNT whyabsnt_lbl
label copy WHYPTLWK whyptlwk_lbl
label copy WNLOOK wnlook_lbl
label values empstat empstat_lbl
label values wkstat wkstat_lbl
label values whyunemp whyunemp_lbl
label values whyabsnt whyabsnt_lbl
label values whyptlwk whyptlwk_lbl
label values wnlook wnlook_lbl


* Consolidate
*-------------------------------------------------------------------------------

* Restrict to desired variables
keep `idvars' `demvars' `empvars'

* Merge in time elapsed since the reference date
merge m:1 tm using `weeks', assert(2 3) keep(3) keepusing(weeks) nogenerate

* Merge in linkability variables
merge 1:1 pid tm using `linkability', assert(3) nogenerate

* Merge in parental information
merge m:1 hid pernum tm using `children', keep(1 3) nogenerate
replace children = 0 if missing(children)

* Organize variables
order `idvars' weeks `linkvars' `demvars' children youngest_child `empvars'


* Finalize extract
*-------------------------------------------------------------------------------

* Label variables
label variable pid             "CPS ID, person record"
label variable hid             "CPS ID, household record
label variable tm              "Year/month"
label variable year            "Year"
label variable month           "Month"
label variable pernum          "Person number in sample unit"
label variable mish            "Month in sample, household level"
label variable wtfinl          "Final basic weight"
label variable lnkfw1mwt       "Longitudinal weight for two adjacent months"
label variable relate          "Relationship to household head"
label variable proxy           "Interview was by proxy"
label variable weeks           "Weeks elapsed since previous reference week"
label variable linked_monthly  "Valid longitudinal link relative to previous month"
label variable linked_complete "Valid longitudinal links across all observations"
label variable female          "Female"
label variable age             "Age"
label variable age_bin         "Age (five-year bins)"
label variable wbho            "Race and ethnicity"
label variable educ            "Educational attainment"
label variable married         "Married"
label variable spouse_present  "Married and spouse is present"
label variable sploc           "Person number of spouse"
label variable state_fips      "State FIPS code"
label variable school_status   "Attendance at high school or college/university"
label variable metro           "Resides in a metropolitan area"
label variable children        "Number of own children under 18 residing in household"
label variable youngest_child  "Age of youngest own child under 18 residing in household"
label variable emp             "Employed"
label variable unemp           "Unemployed"
label variable nlf             "Not in labor force"
label variable lfp             "In labor force"
label variable ftemp           "Full-time employed last week"
label variable ptemp           "Part-time employed last week"
label variable absent          "Employed, not at work last week"
label variable empstat         "Employment status"
label variable wkstat          "Full/part-time status"
label variable selfemp         "Indicator for being self-employed (populated only for the employed)"
label variable occ1990         "3-digit occupation, 1990 basis"
label variable ind1990         "3-digit industry, 1990 basis"
label variable hours           "Hours actually worked last week"
label variable wantjob         "Not in labor force, wants a job"
label variable marginal        "Not in labor force, wants a job, marginally attached"
label variable discouraged     "Not in labor force, wants a job, discouraged worker"
label variable wantjob_reason  "Not in labor force, wants a job, reason for not searching for work"
label variable whyunemp        "Reason for being unemployed"
label variable whynilf         "Reason for being (or major activity while) out of the labor force"
label variable whyabsnt        "Reason for not being at work"
label variable whyptlwk        "Reason for working part-time last week"
label variable wnlook          "Reason for not looking for work during last four weeks"

* Save the cleaned extract
sort pid tm
quietly compress
save "$basepath/data/derived/cps_basic.dta", replace

* Close the log file
unlaunch
