#!/bin/bash

################################################################################
# CLI Demo
# Tour of mycli, a folder based CLI built with the bach libraries:
#   - folder based command structure (cmd/<command>/main, cmd/<command>/<sub>)
#   - docopt specifications (bach parse_args::from_spec): help, version,
#     argument parsing, allowed values, routing to subcommands
#   - local functions run as subcommands (local::<name>)
################################################################################

# Source bach.sh to get the bach command which dynamically loads libraries
# For sourcing libraries in your local context, see the README at ../../README.md
source ../../bach.sh

DEMO_DIR="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")"
__BACH_CONFIG["libs_local_path_default"]="${DEMO_DIR}/.libs"

# Print a command, then run it
run() {
    printf '\n\033[1m$ %s\033[0m\n' "$*"
    "$@"
    printf '\033[2m(exit status: %s)\033[0m\n' "$?"
}

main() {
    cd "$DEMO_DIR" || exit 1
    # Notes are stored in a temporary file for the demo
    export MYCLI_NOTES_FILE
    MYCLI_NOTES_FILE="$(mktemp)"
    trap 'rm -f "$MYCLI_NOTES_FILE"' EXIT

    bach user_msg --h1 "mycli: a folder based CLI built with bach"

    bach user_msg --h2 "1. Help and version, at every level"
    run ./mycli --help
    run ./mycli --version
    run ./mycli notes --help
    run ./mycli notes add --help
    run ./mycli system env --version

    bach user_msg --h2 "2. Leaf command: arguments parsed from its docopt specification"
    run ./mycli greet Ada
    run ./mycli greet Ada Linus --lang=fr --times=2
    run ./mycli greet --shout Grace

    bach user_msg --h2 "3. Validation: usage, allowed values, unknown commands"
    run ./mycli greet
    run ./mycli greet Ada --lang=de
    run ./mycli deploy

    bach user_msg --h2 "4. Group command: subcommands discovered from the folder"
    run ./mycli notes add Buy milk --tag=home
    run ./mycli notes add Read the bach docs
    run ./mycli notes list
    run ./mycli notes list --tag=home --format=json

    bach user_msg --h2 "5. Local functions as subcommands (local::count, local::path)"
    run ./mycli notes count
    run ./mycli notes count --tag=home
    run ./mycli notes count --help

    bach user_msg --h2 "6. Nested groups: mycli system env <command>"
    run ./mycli system info
    run ./mycli system env show HOME SHELL
    run ./mycli system env check HOME MYCLI_UNSET_VARIABLE

    bach user_msg --h2 "7. Global options: the log level is inherited by the subcommands"
    run ./mycli --log-level=debug greet Ada

    bach user_msg --h2 "8. Direct execution: a command script works without the router"
    run ./cmd/notes/list
    run ./cmd/system/env/show USER
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
