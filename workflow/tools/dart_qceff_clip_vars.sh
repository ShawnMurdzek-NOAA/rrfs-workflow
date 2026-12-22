#!/usr/bin/env bash
# shellcheck disable=all
declare -rx PS4='+${SECONDS}s $(basename ${BASH_SOURCE[0]:-${FUNCNAME[0]:-"Unknown"}})[${LINENO}]: '
set -x
date
#
# Purpose: Clip variables in mpasout file so it can be used for DART's QCEFF
#
export HOMErrfs=${HOMErrfs} #comes from the workflow at runtime
export EXECrrfs=${EXECrrfs:-${HOMErrfs}/exec}
export FIXrrfs=${FIXrrfs:-${HOMErrfs}/fix}
export PARMrrfs=${PARMrrfs:-${HOMErrfs}/parm}
export USHrrfs=${USHrrfs:-${HOMErrfs}/ush}
#
# CLI inputs: Input MPAS netCDF file and ens member number
mpas_file=$1
ens_num=$2

# Initial check for variables that need to be clipped
pre_clip_log="pre_clip_${ens_num}.log"
python ${HOMErrfs}/workflow/tools/check_out_of_bounds_mpas_vars.py ${mpas_file} > ${pre_clip_log}
err=$?
if [[ ${err} != 0 ]]; then
  echo "Error in check_out_of_bounds_mpas_vars.py"
  exit 1
fi
n_oob_pre=`tail -1 ${pre_clip_log} | awk '{print $1}' | bc`
echo "${n_oob_pre} out-of-bound variables"

# Perform clipping if necessary
if [[ ${n_oob_pre} > 0 ]]; then

  echo "Performing clipping"
  expression=''

  # Variables that cannot be negative
  positive_vars=( 'q2' 'qv' 'qc' 'qi' 'nc' 'ni' )
  for v in ${positive_vars[@]}; do   
    expression="${expression} where(${v}<0.0) ${v}=0.0;"
  done

  # Variables bounded between 0 and 1
  bnd_0_1_vars=( 'cldfrac' )
  for v in ${bnd_0_1_vars[@]}; do   
    expression="${expression} where(${v}<0.0) ${v}=0.0; where(${v}>1.0) ${v}=1.0;"
  done

  # Perform clipping using NCO
  ncap2 -O -s "${expression}" "${mpas_file}" "${mpas_file}_tmp"
  mv "${mpas_file}_tmp" "${mpas_file}"

  # Secondary check after clipping
  post_clip_log="post_clip_${ens_num}.log"
  python ${HOMErrfs}/workflow/tools/check_out_of_bounds_mpas_vars.py ${mpas_file} > ${post_clip_log}
  n_oob_post=`tail -1 ${post_clip_log} | awk '{print $1}' | bc`

  echo "${n_oob_post} out-of-bound variables after clipping"
  if [[ ${n_oob_post} > 0 ]]; then
    echo "Clipping failed"
    exit 1
  else
    echo "Clipping successful"
  fi

else
  echo "No clipping needed"
fi

exit 0
