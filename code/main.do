*-------------------------------------------------------------------------------
* Description: Run project scripts in sequence.
*-------------------------------------------------------------------------------


* Configure settings and flesh out directory structure
*-------------------------------------------------------------------------------

* Configure settings
do "./profile.do" --install

* Indicate whether to run specifications
global estimate = 1

* Create non-tracked directories
shell mkdir "$basepath/data"
shell mkdir "$basepath/logs"
shell mkdir "$basepath/logs/build"
shell mkdir "$basepath/logs/learn"
shell mkdir "$basepath/logs/share"
shell mkdir "$basepath/models"
shell mkdir "$basepath/models/learn"
shell mkdir "$basepath/models/share"
shell mkdir "$basepath/output"
shell mkdir "$basepath/output/learn"
shell mkdir "$basepath/output/share"


* Start logging
*-------------------------------------------------------------------------------

capture log close mainlog
log using "$basepath/logs/main.log", name(mainlog) text replace


* Run scripts in intended sequence
*-------------------------------------------------------------------------------

* Prepare data
do "$basepath/code/build/build_geo.do"
do "$basepath/code/build/build_cps_basic.do"
do "$basepath/code/build/build_laus.do"

* Analyze data
do "$basepath/code/share/demog_correlates.do"
do "$basepath/code/share/event_study.do"
do "$basepath/code/share/lf_exits.do"
do "$basepath/code/share/local_conditions.do"
do "$basepath/code/share/mismatch_demog_bars.do"
do "$basepath/code/share/mismatch_demog_scatter.do"
do "$basepath/code/share/nlf_wj.do"
do "$basepath/code/share/nlf_wj_lfpr_lifecycle.do"
do "$basepath/code/share/nlf_wj_lfpr_parents.do"
do "$basepath/code/share/nlf_wj_lifecycle_activity.do"
do "$basepath/code/share/nlf_wj_lifecycle_demog.do"
do "$basepath/code/share/nlf_wj_lifecycle_reason.do"
do "$basepath/code/share/rotations.do"
do "$basepath/code/share/seasonality_age.do"
do "$basepath/code/share/seasonality_childcare.do"
do "$basepath/code/share/seasonality_students.do"
do "$basepath/code/share/transition_emp.do"
do "$basepath/code/share/transition_emp_wjreason.do"

* Close the log file
log close mainlog
