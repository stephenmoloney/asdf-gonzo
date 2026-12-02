#!/bin/bash
# shellcheck shell=bash disable=SC1090,SC1091,SC1094

set -o errexit
set -o nounset
set -o pipefail
set -o errtrace

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ci.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/list-all.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/download-many.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/install-many.sh"

"$@"
