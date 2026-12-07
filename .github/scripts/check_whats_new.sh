#!/usr/bin/env bash
# Checks the "What's new" texts of Google Play before a release: one file per
# language, not empty, and 500 characters at most. The same text as the
# previous version is allowed, such as a short "Improvements and fixes".
set -euo pipefail

# The app whose texts are checked, relative to the root of the repository.
APP_DIR=${APP_DIR:-apps/protein_calculator}

dir=${APP_DIR}/store/whatsnew
languages=(fr-FR en-US)
max_length=500
errors=0

for language in "${languages[@]}"; do
  file="${dir}/whatsnew-${language}"
  if [[ ! -s "$file" ]]; then
    echo "::error file=${file}::Missing or empty What's new text for ${language}."
    errors=$((errors + 1))
    continue
  fi
  length=$(tr -d '\r' <"$file" | wc -m)
  if ((length > max_length)); then
    echo "::error file=${file}::What's new text for ${language} has ${length} characters, ${max_length} at most."
    errors=$((errors + 1))
  fi
  echo "${language}: ${length} characters"
done

exit $((errors > 0))
