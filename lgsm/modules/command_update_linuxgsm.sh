#!/bin/bash
# LinuxGSM command_update_linuxgsm.sh module
# Author: Daniel Gibbs
# Contributors: https://linuxgsm.com/contrib
# Website: https://linuxgsm.com
# Description: Deletes the modules dir to allow re-downloading of modules from GitHub.

commandname="UPDATE-LGSM"
commandaction="Updating LinuxGSM"
moduleselfname="$(basename "$(readlink -f "${BASH_SOURCE[0]}")")"
fn_firstcommand_set

fn_print_dots ""
check.sh
info_distro.sh
info_game.sh

# Prevent github from using a cached version of the file if dev-debug is enabled.
nocache=()
if [ -f "${rootdir}/.dev-debug" ]; then
	nocache=(-H "Cache-Control: no-cache" -H "Pragma: no-cache")
fi

fn_script_log_info "Updating LinuxGSM"

fn_print_dots "Selecting repo"
fn_script_log_info "Selecting repo"
# Select remotereponame
# All checks use the GitHub URL template defined in linuxgsm.sh. This allows
# mirror/CDN sources (e.g. jsDelivr) to be used when GitHub is unreachable.
# The template that is reachable is stored so it is used for all checks below.
remotereponame="GitHub"
githuburl_check_template="${githuburltemplate}"
githuburl_check="$(fn_github_url "${githuburl_check_template}" "${githubbranch}" "" "linuxgsm.sh")"
curl "${nocache[@]}" --connect-timeout 3 -IsfL "${githuburl_check}" 1> /dev/null
exitcode=$?
if [ "${exitcode}" -ne 0 ] && [ -n "${githuburlbackup}" ]; then
	remotereponame="Backup"
	githuburl_check_template="${githuburlbackup}"
	githuburl_check="$(fn_github_url "${githuburl_check_template}" "${githubbranch}" "" "linuxgsm.sh")"
	curl "${nocache[@]}" --connect-timeout 3 -IsfL "${githuburl_check}" 1> /dev/null
	exitcode=$?
fi
if [ "${exitcode}" -ne 0 ]; then
	fn_print_fail_nl "Selecting repo: Unable to access the configured LinuxGSM repository"
	fn_script_log_fail "Selecting repo: Unable to access the configured LinuxGSM repository"
	core_exit.sh
else
	fn_print_ok_nl "Selecting repo: ${remotereponame}"
fi

# Check linuxsm.sh
echo -en "checking ${remotereponame} script [ ${italic}linuxgsm.sh${default} ]\c"
githuburl_check="$(fn_github_url "${githuburl_check_template}" "${githubbranch}" "" "linuxgsm.sh")"
curl "${nocache[@]}" --connect-timeout 3 -IsfL "${githuburl_check}" 1> /dev/null
exitcode=$?
if [ "${exitcode}" -ne 0 ]; then
	fn_print_fail_eol_nl
	fn_script_log_fail "Checking ${remotereponame} linuxgsm.sh"
	fn_script_log_fail "Curl returned error: ${exitcode}"
	core_exit.sh
fi

tmp_script_diff=$(diff "${tmpdir}/linuxgsm.sh" <(curl "${nocache[@]}" --connect-timeout 3 -s "${githuburl_check}"))

if [ "${tmp_script_diff}" != "" ]; then
	fn_print_update_eol_nl
	fn_script_log "Checking ${remotereponame} script linuxgsm.sh"
	rm -f "${tmpdir:?}/linuxgsm.sh"
	fn_fetch_file_github "" "linuxgsm.sh" "${tmpdir}" "nochmodx" "norun" "noforcedl" "nohash"
else
	fn_print_skip_eol_nl
	fn_script_log_pass "Checking ${remotereponame} script linuxgsm.sh"
fi

# Check gameserver.sh
# Compare gameserver.sh against linuxgsm.sh in the tmp dir.
# Ignoring server specific vars.
echo -en "checking script [ ${italic}${selfname}${default} ]\c"
fn_script_log_info "Checking ${selfname}"
script_diff=$(diff <(sed '\/shortname/d;\/gameservername/d;\/gamename/d;\/githubuser/d;\/githubrepo/d;\/githubbranch/d' "${tmpdir}/linuxgsm.sh") <(sed '\/shortname/d;\/gameservername/d;\/gamename/d;\/githubuser/d;\/githubrepo/d;\/githubbranch/d' "${rootdir}/${selfname}"))
if [ "${script_diff}" != "" ]; then
	fn_print_update_eol_nl
	fn_script_log "Checking script ${selfname}"
	echo -en "backup ${selfname}\c"
	fn_script_log_info "Backup script ${selfname}"
	if [ ! -d "${backupdir}/script" ]; then
		mkdir -p "${backupdir}/script"
	fi
	scriptbackup="${backupdir}/script/${selfname}-$(date +"%m_%d_%Y_%M").bak"
	cp "${rootdir}/${selfname}" "${scriptbackup}"
	exitcode=$?
	if [ "${exitcode}" -ne 0 ]; then
		fn_print_fail_eol_nl
		fn_script_log_fail "Backup ${selfname}"
		core_exit.sh
	else
		fn_print_ok_eol_nl
		fn_script_log_pass "Backup script ${selfname}"
		echo -e "backup location [ ${scriptbackup} ]"
		fn_script_log_pass "Backup location ${scriptbackup}"
	fi

	echo -en "copying ${selfname}"
	fn_script_log_info "Copying ${selfname}"
	cp "${tmpdir}/linuxgsm.sh" "${tmpdir}/${selfname}.update" \
		&& sed -i \
			-e "s+shortname=\"core\"+shortname=\"${shortname}\"+g" \
			-e "s+gameservername=\"core\"+gameservername=\"${gameservername}\"+g" \
			-e "s+gamename=\"core\"+gamename=\"${gamename}\"+g" \
			-e "s+githubuser=\"GameServerManagers\"+githubuser=\"${githubuser}\"+g" \
			-e "s+githubrepo=\"LinuxGSM\"+githubrepo=\"${githubrepo}\"+g" \
			-e "s+githubbranch=\"master\"+githubbranch=\"${githubbranch}\"+g" \
			"${tmpdir}/${selfname}.update"
	exitcode=$?
	if [ "${exitcode}" -ne 0 ]; then
		fn_print_fail_eol_nl
		fn_script_log_fail "Preparing ${selfname} in ${tmpdir}"
		rm -f "${tmpdir:?}/${selfname}.update"
		core_exit.sh
	fi

	cp "${tmpdir}/${selfname}.update" "${rootdir}/${selfname}"
	exitcode=$?
	rm -f "${tmpdir:?}/${selfname}.update"
	if [ "${exitcode}" -ne 0 ]; then
		fn_print_fail_eol_nl
		fn_script_log_fail "copying ${selfname}"
		echo -en "restoring ${selfname} from backup\c"
		fn_script_log_info "Restoring ${selfname} from ${scriptbackup}"
		if cp "${scriptbackup}" "${rootdir}/${selfname}"; then
			fn_print_ok_eol_nl
			fn_script_log_pass "Restoring ${selfname} from backup"
		else
			fn_print_fail_eol_nl
			fn_script_log_fail "Restoring ${selfname} from backup ${scriptbackup}"
		fi
		core_exit.sh
	else
		fn_print_ok_eol_nl
		fn_script_log_pass "copying ${selfname}"
	fi
else
	fn_print_skip_eol_nl
	fn_script_log_info "Checking ${selfname}"
fi

# Check _default.cfg.
echo -en "checking ${remotereponame} config [ ${italic}_default.cfg${default} ]\c"
fn_script_log_info "Checking ${remotereponame} config _default.cfg"
githuburl_check="$(fn_github_url "${githuburl_check_template}" "${githubbranch}" "lgsm/config-default/config-lgsm/${gameservername}" "_default.cfg")"
curl "${nocache[@]}" --connect-timeout 3 -IsfL "${githuburl_check}" 1> /dev/null
exitcode=$?
if [ "${exitcode}" -ne 0 ]; then
	fn_print_fail_eol_nl
	fn_script_log_fail "Checking ${remotereponame} config _default.cfg"
	fn_script_log_fail "Curl returned error: ${exitcode}"
	core_exit.sh
fi

config_file_diff=$(diff "${configdirdefault}/config-lgsm/${gameservername}/_default.cfg" <(curl "${nocache[@]}" --connect-timeout 3 -s "${githuburl_check}"))

if [ "${config_file_diff}" != "" ]; then
	fn_print_update_eol_nl
	fn_script_log "Checking ${remotereponame} config _default.cfg"
	rm -f "${configdirdefault:?}/config-lgsm/${gameservername:?}/_default.cfg"
	fn_fetch_file_github "lgsm/config-default/config-lgsm/${gameservername}" "_default.cfg" "${configdirdefault}/config-lgsm/${gameservername}" "nochmodx" "norun" "noforce" "nohash"
	alert="config"
	alert.sh
else
	fn_print_skip_eol_nl
	fn_script_log_pass "Checking ${remotereponame} config _default.cfg"
fi

# Check distro csv. ${datadir}/${distroid}-${distroversioncsv}.csv
if [ -f "${datadir}/${distroid}-${distroversioncsv}.csv" ]; then
	echo -en "checking ${remotereponame} config [ ${italic}${distroid}-${distroversioncsv}.csv${default} ]\c"
	fn_script_log_info "Checking ${remotereponame} ${distroid}-${distroversioncsv}.csv"
	githuburl_check="$(fn_github_url "${githuburl_check_template}" "${githubbranch}" "lgsm/data" "${distroid}-${distroversioncsv}.csv")"
	curl "${nocache[@]}" --connect-timeout 3 -IsfL "${githuburl_check}" 1> /dev/null
	exitcode=$?
	if [ "${exitcode}" -ne 0 ]; then
		fn_print_fail_eol_nl
		fn_script_log_fail "Checking ${remotereponame} ${distroid}-${distroversioncsv}.csv"
		fn_script_log_fail "Curl returned error: ${exitcode}"
		core_exit.sh
	fi

	config_file_diff=$(diff "${datadir}/${distroid}-${distroversioncsv}.csv" <(curl "${nocache[@]}" --connect-timeout 3 -s "${githuburl_check}"))

	if [ "${config_file_diff}" != "" ]; then
		fn_print_update_eol_nl
		fn_script_log "Checking ${remotereponame} ${distroid}-${distroversioncsv}.csv"
		rm -f "${datadir:?}/${distroid}-${distroversioncsv}.csv"
		fn_fetch_file_github "lgsm/data" "${distroid}-${distroversioncsv}.csv" "${datadir}" "nochmodx" "norun" "noforce" "nohash"
	else
		fn_print_skip_eol_nl
		fn_script_log_pass "Checking ${remotereponame} ${distroid}-${distroversioncsv}.csv"
	fi
fi
# Check and update modules.
if [ -n "${modulesdir}" ]; then
	if [ -d "${modulesdir}" ]; then
		(
			cd "${modulesdir}" || exit
			for modulefile in *; do
				# check if module exists in the repo and remove if missing.
				# commonly used if module names change.
				echo -en "checking ${remotereponame} module [ ${italic}${modulefile}${default} ]\c"
				github_file_url_dir="lgsm/modules"
				githuburl_check="$(fn_github_url "${githuburl_check_template}" "${githubbranch}" "${github_file_url_dir}" "${modulefile}")"
				curl "${nocache[@]}" --connect-timeout 3 -IsfL "${githuburl_check}" 1> /dev/null
				exitcode=$?
				if [ "${exitcode}" -ne 0 ]; then
					fn_print_error_eol_nl
					fn_script_log_error "Checking ${remotereponame} module ${modulefile}"
					echo -en "removing module ${modulefile}...\c"
					if ! rm -f "${modulefile:?}"; then
						fn_print_fail_eol_nl
						fn_script_log_fail "Removing module ${modulefile}"
						core_exit.sh
					else
						fn_print_ok_eol_nl
						fn_script_log_pass "Removing module ${modulefile}"
					fi
				else
					# compare file
					module_file_diff=$(diff "${modulesdir}/${modulefile}" <(curl "${nocache[@]}" --connect-timeout 3 -s "${githuburl_check}"))

					# results
					if [ "${module_file_diff}" != "" ]; then
						fn_print_update_eol_nl
						fn_script_log "Checking ${remotereponame} module ${modulefile}"
						rm -rf "${modulesdir:?}/${modulefile}"
						fn_update_module
					else
						fn_print_skip_eol_nl
						fn_script_log_pass "Checking ${remotereponame} module ${modulefile}"
					fi
				fi
			done
		)
	fi
fi

fn_print_ok_nl "Updating modules"
fn_script_log_pass "Updating modules"

core_exit.sh
