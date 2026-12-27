#!/bin/bash
mapfile -d '' RESULTS < <(find . -type d -path '*/test/output/reference' -print0 | sort -z)

for d in "${RESULTS[@]}"
do
  find "$d" -type f \( -name firestarr.log -o -name logfile.txt -o -name settings.ini \) -print -delete
  rm -rf "$d/bad_projection" "$d/America" "$d/UTC"
done

for a in "${RESULTS[@]}"
do
  for b in "${RESULTS[@]}"
  do
    a_name=$(basename "${a%/test/output/reference}")
    b_name=$(basename "${b%/test/output/reference}")
    diff -rqw "$a" "$b" > "${a_name}_vs_${b_name}.diff" 2>&1
  done
done
