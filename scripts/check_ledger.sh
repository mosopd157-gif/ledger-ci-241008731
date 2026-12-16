#!/usr/bin/env bash

failures=0

check_structure() {
    echo "Phase 1: Checking project structure..."

    if [[ -d batches && -d scripts && -d tests/sample_batches && -f tests/expected_output.txt ]]; then
        echo "PASS: Project structure is valid"
    else
        echo "FAIL: Missing project files"
        ((failures++))
    fi
}

check_script_hygiene() {
    echo "Phase 2: Checking scripts..."

    for script in scripts/generate_ledger.sh scripts/check_ledger.sh; do
        if [[ ! -f "$script" ]]; then
            echo "FAIL: Missing $script"
            ((failures++))
            continue
        fi

        if [[ "$(head -n 1 "$script")" != "#!/usr/bin/env bash" ]]; then
            echo "FAIL: Invalid shebang in $script"
            ((failures++))
        elif [[ ! -x "$script" ]]; then
            echo "FAIL: $script is not executable"
            ((failures++))
        elif ! bash -n "$script"; then
            echo "FAIL: Syntax error in $script"
            ((failures++))
        else
            echo "PASS: $script"
        fi
    done
}

check_secrets() {
    echo "Phase 3: Scanning for secrets..."

    if grep -nE 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/*.csv scripts/generate_ledger.sh 2>/dev/null; then
        echo "FAIL: Potential secret found"
        ((failures++))
    else
        echo "PASS: No secrets found"
    fi
}

check_csv_schema() {
    echo "Phase 4: Validating CSV files..."

    local found=0

    for file in batches/*.csv; do
        [[ -f "$file" ]] || continue
        found=1

        while IFS=, read -r tx_id category status amount extra; do

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "FAIL: Invalid columns in $file"
                ((failures++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "FAIL: Invalid status in $file"
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]] || (( amount <= 0 )); then
                echo "FAIL: Invalid amount in $file"
                ((failures++))
            fi

        done < "$file"
    done

    if (( found == 0 )); then
        echo "FAIL: No batch CSV files found"
        ((failures++))
    else
        echo "CSV validation completed"
    fi
}

check_functional_test() {
    echo "Phase 5: Running functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "PASS: Functional test"
    else
        echo "FAIL: Functional test"
        ((failures++))
    fi
}

check_structure
check_script_hygiene
check_secrets
check_csv_schema
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
