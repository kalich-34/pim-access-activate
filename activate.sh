#!/usr/bin/env bash

set -uo pipefail

# ==========================================================
# Azure PIM Bulk Activator
# Works with netr0m/az-pim-cli
# ==========================================================

GREEN="\033[0;32m"
YELLOW="\033[1;33m"
RED="\033[0;31m"
BLUE="\033[0;34m"
NC="\033[0m"

DURATION=480
REASON="Bulk activation"

success() {
    echo -e "${GREEN}✓ $*${NC}"
}

warn() {
    echo -e "${YELLOW}⚠ $*${NC}"
}

error() {
    echo -e "${RED}✗ $*${NC}"
}

info() {
    echo -e "${BLUE}➜ $*${NC}"
}

banner() {
    echo
    echo -e "${BLUE}=================================================${NC}"
    echo -e "${BLUE} Azure PIM Bulk Activation${NC}"
    echo -e "${BLUE}=================================================${NC}"
    echo
}

check_requirements() {

    command -v az >/dev/null 2>&1 || {
        error "az cli not installed"
        exit 1
    }

    command -v az-pim-cli >/dev/null 2>&1 || {
        error "az-pim-cli not installed"
        exit 1
    }

    command -v awk >/dev/null 2>&1 || {
        error "awk not installed"
        exit 1
    }

    success "Requirements validated"
}

ensure_login() {

    if ! az account show >/dev/null 2>&1; then
        warn "Azure login required..."
        az login
    fi

    ACCOUNT=$(az account show --query name -o tsv)

    success "Logged in to: ${ACCOUNT}"
}

activate_resources() {

    info "Checking Azure Resource roles..."

    OUTPUT=$(az-pim-cli list resources 2>/dev/null)

    [[ -z "$OUTPUT" ]] && {
        warn "No eligible resource assignments found"
        return
    }

    CURRENT_SCOPE=""

    while IFS= read -r line; do

        if [[ "$line" =~ ^==.*==$ ]]; then
            CURRENT_SCOPE=$(echo "$line" | sed 's/^== //' | sed 's/ ==$//')
            continue
        fi

        if [[ "$line" =~ "-" ]]; then

            ROLE=$(echo "$line" | sed 's/-//' | xargs)

            info "Activating [$ROLE] on [$CURRENT_SCOPE]"

            RESULT=$(
                az-pim-cli activate resource \
                    --name "$CURRENT_SCOPE" \
                    --role "$ROLE" \
                    --duration "$DURATION" \
                    --reason "$REASON" \
                    2>&1
            )

            if echo "$RESULT" | grep -qiE "already|active"; then
                warn "$ROLE already active"
            elif echo "$RESULT" | grep -qiE "successful|Active|Provisioned"; then
                success "$ROLE activated"
            else
                error "$ROLE failed"
                echo "$RESULT"
            fi
        fi

    done <<< "$OUTPUT"
}


main() {

    banner

    check_requirements

    ensure_login

    echo
    activate_resources

    echo
    success "PIM activation run completed"
}

main "$@"
