# check_negative_mpas_vars.py
#
# module load conda/latest
# conda activate npl
import xarray as xr
import numpy as np
import sys, os, glob
from pathlib import Path

# Usage: python check_negative_ensemble.py <nc_file>

if len(sys.argv) < 2:
    print("Usage: python check_negative_ensemble.py <nc_file>")
    sys.exit(1)

infn = sys.argv[1]

positive_vars = [ "q2", "qv", "qc", "qi", "nc", "ni" ]
bnd_0_1_vars = [ "cldfrac" ]
ntot = 0

path = Path(infn)
if not path.exists():
    raise ValueError(f"File not found: {path}")

with xr.open_dataset(infn) as ds:

    # These variables should be positive
    for xv in positive_vars:
       data = ds[xv].values
       n = np.count_nonzero(data < 0.0)
       if n > 0:
          vmin = float(data[data < 0.0].min())
          print(f"{xv} has {n:,} negative values (min={vmin:.3e})")
          ntot = ntot + n

    # These variables should be [0, 1]
    for xv in bnd_0_1_vars:
       data = ds[xv].values
       n = np.count_nonzero(np.logical_or(data < 0.0, data > 1.0))
       if n > 0:
          print(f"{xv} has {n:,} out-of-bounds values")
          ntot = ntot + n

print(f"\n{ntot} out-of-bounds values in total.")
