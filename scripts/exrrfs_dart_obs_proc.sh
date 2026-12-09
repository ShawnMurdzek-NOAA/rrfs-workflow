#!/usr/bin/env bash
# shellcheck disable=SC1091,SC2154,SC2086,SC2068
declare -rx PS4='+${SECONDS}s $(basename ${BASH_SOURCE[0]:-${FUNCNAME[0]:-"Unknown"}})[${LINENO}]: '
set -x

cpreq=${cpreq:-cpreq}
cd "${DATA}" || exit 1

#
#-----------------------------------------------------------------------
#
# Observation types to consider
#
#-----------------------------------------------------------------------
#

# Only support AIRCAR and ADPSFC for now, may add other obs later
all_obs=( "aircar" "adpsfc" )

#
#-----------------------------------------------------------------------
#
# Add obs errors to IODA files and convert to obs_seq files
#
#-----------------------------------------------------------------------
#

# Obs errors to add to IODA files
ln -snf "${FIXrrfs}/dart/errtable.rrfs" .

# Copy over DART IODA to obs_seq converter
cp -r ${HOMErrfs}/workflow/sideload/aux_dart/DART/pytools/pyjedi/src/pyjedi .

# Loop over all obs
for ob in ${all_obs[@]}; do
  ioda_name="ioda_${ob}.nc"
  full_path="${COMOUT}/ioda_bufr/${WGF}/${ioda_name}"
  if [[ -s ${full_path} ]]; then
    ln -snf "${full_path}" "${ioda_name}"
    
    # File names
    ioda_filter="${ob}_time_filtered.nc"
    ioda_err="${ob}_with_err.nc"
    obs_seq_out="${ob}_obs_seq.out"
    pyjedi_yaml="${ob}.yml"
    ln -snf "${FIXrrfs}/dart/${pyjedi_yaml}" .

    # Filter obs based on timeOffset
    ${HOMErrfs}/workflow/tools/filter_ioda_by_timeOffset.py \
            ${ioda_name} \
            --min -${DART_DA_HALF_WINDOW} \
            --max ${DART_DA_HALF_WINDOW} \
            --out_fname ${ioda_filter}

    # Additional timeOffset filter for near-surface obs
    # Only select observations with timeOffset closest to 0
    # This removes multiple observations from the same location at different times
    # Also enable option to pre-filter surface obs based on Quality Marker flag
    if [ ${ob} == "adpsfc" ]; then
      ioda_filter2="${ob}_time_filtered2.nc"
      ${HOMErrfs}/workflow/tools/filter_sfc_obs_by_closest_timeOffset.py \
	      -i ${ioda_filter} \
	      -o ${ioda_filter2} \
	      --filter-qc
      ioda_filter=${ioda_filter2}
    fi

    # Add obs errors to IODA file
    ${HOMErrfs}/workflow/tools/modify_ioda_for_dart.py \
            ${ioda_filter} \
            errtable.rrfs \
            --out_fname ${ioda_err} \
	    --moisture_var "dewpointTemperature"

    # Convert to obs_seq file
    python -m pyjedi.ioda2obsq ${pyjedi_yaml} ${ioda_err} ${obs_seq_out}

  else
    echo "WARNING: The following IODA file is NOT available"
    echo ${full_path}
  fi
done

#
#-----------------------------------------------------------------------
#
# Combine obs_seq files into a single file
#
#-----------------------------------------------------------------------
#

obs_seq_names=( *_obs_seq.out )
n_files=${#obs_seq_names[@]}
if [[ ${n_files} == 0 ]]; then
  echo "ERROR: No DART obs_seq files created"
  exit 1
elif [[ ${n_files} == 1 ]]; then
  cp ${obs_seq_names[@]} obs_seq.out
else
  printf "%s\n" "${obs_seq_names[@]}" > obs_seq_list.txt
  ${HOMErrfs}/workflow/tools/concatenate_dart_obs_seq.py \
            obs_seq_list.txt \
            --out_fname obs_seq.out
fi

#
#-----------------------------------------------------------------------
#
# Perform additional preprocessing (e.g., aircraft superobbing
#
#-----------------------------------------------------------------------
#

echo "ERROR: Have not added code for additional DART obs_seq.out preprocessing yet (e.g., superobbing)"
exit 1

# Save final obs_seq file
${cpreq} obs_seq.out "${COMOUT}/dart_obs_proc/${WGF}/obs_seq.out"

exit 0
