#!/bin/bash

################################################################################
# mycli command initialization
################################################################################
# Description:
#   Sourced at the top of every command script of the demo CLI (the `mycli`
#   entry point, the `cmd/**/main` group scripts and the leaf commands):
#     - imports bach: sources bach.sh and sets where the libraries are stored,
#     - initializes the configuration of the bach cli library,
#   so that each command script can call:
#     bach cli::parse "$SPEC" "$@"   # parse its arguments (leaf command)
#     bach cli::route "$SPEC" "$@"   # run its subcommand (group command)
#
#   The configuration is set in every script: bash cannot export the bach
#   configuration (associative arrays) to the scripts executed by the router.
#
# Usage (from a command script; adapt the ../ depth to the script location):
#   source "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../../init-cmd.sh"
################################################################################

# Root folder of the CLI (the folder of the mycli entry point)
CLI_ROOT="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")"

# In the demo, bach.sh is the one of the repository. In a real CLI, download it
# once in the CLI folder (e.g. lib/bach/bach.sh) and source it from there.
# shellcheck source=../../bach.sh
source "${CLI_ROOT}/../../bach.sh"
# Libraries are looked up (and downloaded when missing) next to the CLI, whatever
# the current directory. When run from a clone of bach, they link to libs/.
__BACH_CONFIG["libs_local_path_default"]="${CLI_ROOT}/.libs"
# Keep the internal messages of the bach loader quiet
__BACH_CONFIG["log_level"]="warning"
# The bach log level is read from LOG_LEVEL: exported by `mycli --log-level=<level>`
# so that every command script executed by the router inherits it.
export LOG_LEVEL="${LOG_LEVEL:-warning}"

# Configuration of the bach cli library
bach cli::config::name "mycli"
# cmd/notes/add is the command "mycli notes add"
bach cli::config::commands_root_path "${CLI_ROOT}/cmd"
# Files of a command folder that are not subcommands
bach cli::config::exclude_list "const,*.md"
