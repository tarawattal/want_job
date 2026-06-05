*-------------------------------------------------------------------------------
* Description: Configure project-wide settings.
*-------------------------------------------------------------------------------


* Initial configuration
*-------------------------------------------------------------------------------

* Specify Stata version on which code was developed and tested
version 15.1

* Reset programs and settings
discard
clear all

* Set default execution behavior
local install = 0

* Let user override default behavior via command-line arguments
while "`1'" != "" {
	if "`1'" == "--install" {
		local install = 1
	}
	else {
		display as error _n `"profile.do: "`1'" is an invalid command-line option"'
		exit = 9
	}

	macro shift
}


* Determine location of project folder
*-------------------------------------------------------------------------------

* Extract root of project directory (must be current directory or its immediate parent)
local pwd = c(pwd)
if regexm("`c(pwd)'", "(.+)/code(/[^/]*)?$") {
	global basepath `=regexs(1)'
}
else {
	display as error "Error in profile.do: could not verify project directory." _n
	exit = 9
}


* Configure Stata settings
*-------------------------------------------------------------------------------

* Specify location of font files
global fontdir "$basepath/libraries/fonts"

* Configure settings
set varabbrev off
set more off
set maxvar 32000
set matsize 11000


* Install/update .ado files
*-------------------------------------------------------------------------------

* Remove personal directories from the adopath
capture adopath - PERSONAL
capture adopath - PLUS
capture adopath - OLDPLACE

* Add project libraries to the adopath
quietly adopath + "$basepath/libraries"
quietly adopath + "$basepath/libraries/ado"
quietly adopath + "$basepath/libraries/schemes"
quietly adopath + "$basepath/libraries/ssc"

* Force Stata to search only the project directory for "personal" ado files
sysdir set PERSONAL "$basepath/libraries"

* If requested: install SSC packages
if `install' == 1 {
	* Store SSC packages within the project directory
	capture confirm file "$basepath/libraries/ssc/"
	if _rc != 0 {
		mkdir "$basepath/libraries/ssc/"
	}

	net set ado "$basepath/libraries/ssc"

	* Install SSC packages
	ssc install addplot, replace
	ssc install coefplot, replace
	ssc install confirmdir, replace
	ssc install distinct, replace
	ssc install estout, replace
	ssc install filelist, replace
	ssc install freduse, replace
	ssc install ftools, replace
	ssc install gtools, replace
	ssc install gzsave, replace
	ssc install ipfraking, replace
	ssc install ivreg2, replace
	ssc install labutil, replace
	ssc install ranktest, replace
	ssc install reghdfe, replace
	ssc install savesome, replace
	ssc install xlincom, replace
	mata: mata mlib index

	* Install non-SSC packages
	net install grc1leg, from(https://www.stata.com/users/vwiggins) replace
}

* Update gtools (https://github.com/mcaceresb/stata-gtools/issues/61)
mata: mata mlib index


* Define subroutines to create filepaths, automate logging, and reset settings
*-------------------------------------------------------------------------------

* Clear memory and initialize the log file
capture program drop launch
program define launch
	* Specify the relative filepath within $basepath/[subdir]/...
	syntax, path(string)

	* Reset memory, without discarding .ado files
	clear
	clear results
	clear matrix
	estimates clear

	* Create models subdirectory where appropriate
	if inlist(substr("`path'", 1, 5), "learn", "share") {
		shell mkdir -p "$basepath/models/`path'"
	}

	* Create output subdirectory where appropriate
	if inlist(substr("`path'", 1, 5), "learn") {
		shell mkdir -p "$basepath/output/`path'"
	}

	* Initialize subordinate log file, with user identification
	capture log close sublog
	log using "$basepath/logs/`path'.log", name(sublog) text replace
end

* Close the log file when requested
capture program drop unlaunch
program define unlaunch
	capture log query sublog
	if _rc == 0 {
		log close sublog
	}
end


* Other settings
*-------------------------------------------------------------------------------

* General graph appearance
