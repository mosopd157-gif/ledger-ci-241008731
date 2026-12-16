#!/usr/bin/env bash

target_dir="${1:-batches}"
maintainer_id="241008731"
high_value_limit=550
CARD_NUMBER=4111-2222-3333-4444
if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: Directory not found: $target_dir" >&2
    exit 1
fi

csv_files=("$target_dir"/*.csv)

if [[ ! -f "${csv_files[0]}" ]]; then
    echo "ERROR: No CSV files found in $target_dir" >&2
    exit 1
fi

total_transactions=0
approved_volume=0
issues=0
high_value_count=0

declare -A category_transactions
declare -A category_approved
declare -A category_issues

for file in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do

        ((total_transactions++))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            ((category_approved["$category"] += amount))
        else
            ((issues++))
            ((category_issues["$category"]++))
        fi

        ((category_transactions["$category"]++))

        if (( amount > high_value_limit )); then
            ((high_value_count++))
        fi

    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_transactions"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>\$$high_value_limit): $high_value_count"
echo "## Breakdown by Category"

for category in "${!category_transactions[@]}"; do

    transactions=${category_transactions[$category]}
    approved=${category_approved[$category]:-0}
    category_issue=${category_issues[$category]:-0}

    if (( category_issue > 0 )); then
        result="[REVIEW]"
    else
        result="[CLEAR]"
    fi

    echo "-$category: $transactions transactions (\$$approved approved, $category_issue issues) $result"

done | sort
