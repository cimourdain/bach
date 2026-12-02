#!/bin/bash

# Test suite for bach::cli
#
# The parse and route functions read the location of the calling script: they are
# tested with a fixture CLI written in a temporary folder, whose scripts are executed.

SCRIPT_DIR=""
FIXTURE_DIR=""

# Write an executable file of the fixture CLI
# Arguments:
#   $1: path relative to the fixture folder, $2: content
test_write_fixture_file() {
    mkdir -p "$(dirname -- "${FIXTURE_DIR}/$1")"
    printf '%s\n' "$2" > "${FIXTURE_DIR}/$1"
    chmod +x "${FIXTURE_DIR}/$1"
}

# Build the fixture CLI:
#   app                  entry point (--verbose group option, hook)
#   cmd/greet            leaf command
#   cmd/grp/main         group with a local::hello function
#   cmd/grp/sub.sh       leaf command with the .sh extension
#   cmd/grp/const        excluded from the subcommands
#   cmd/grp/notes.md     excluded from the subcommands
#   cmd/grp/nested/main  nested group
#   cmd/grp/nested/leaf  leaf command
#   cmd/grp/broken/sub/deeper/  folders without main nor executable script
test_create_fixture() {
    FIXTURE_DIR="$(mktemp -d)"
    local bootstrap
    bootstrap="source '${SCRIPT_DIR}/../bach.sh'
__BACH_CONFIG[libs_local_path_default]='${SCRIPT_DIR}'
__BACH_CONFIG[log_level]=warning
export LOG_LEVEL=warning
bach cli::config::name app
bach cli::config::commands_root_path '${FIXTURE_DIR}/cmd'
bach cli::config::exclude_list 'const,*.md'"
    # Print the parsed options, sorted
    local show='declare -n opts="${__BACH_PARSED_ARGS[options]}"
for k in $(printf "%s\n" "${!opts[@]}" | sort); do echo "$k=${opts[$k]}"; done'

    test_write_fixture_file "app" "#!/bin/bash
${bootstrap}
SPEC='App.

Usage:
  {{CMD}} [--verbose] <command> [<args>...]

Commands:
{{COMMANDS}}

Arguments:
  <command>  Command [choices: {{COMMAND_CHOICES}}]

Version: 9.9.9
'
cli::on_group_options() { echo \"hook verbose=\${__BACH_CLI_GROUP_ARGS[verbose]}\"; }
bach cli::route \"\$SPEC\" \"\$@\""

    test_write_fixture_file "cmd/greet" "#!/bin/bash
# summary: Greet someone
${bootstrap}
SPEC='Greet.

Usage:
  {{CMD}} [--lang=<lang>] <name>

Options:
  --lang=<lang>  Language [default: en] [choices: en, fr]

Version: 1.2.3
'
bach cli::parse \"\$SPEC\" \"\$@\" || exit 1
${show}"

    test_write_fixture_file "cmd/grp/main" "#!/bin/bash
# summary: A group
${bootstrap}
local::hello() { # summary: Say hello locally
    bach cli::parse 'Usage:
  {{CMD}} [--loud]' \"\$@\" || return 1
    ${show}
}
bach cli::route 'Group.

Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}

Arguments:
  <command>  Command [choices: {{COMMAND_CHOICES}}]
' \"\$@\""

    test_write_fixture_file "cmd/grp/sub.sh" "#!/bin/bash
# summary: Sub command
${bootstrap}
bach cli::parse 'Usage:
  {{CMD}} [--flag] [<item>...]' \"\$@\" || exit 1
${show}"

    test_write_fixture_file "cmd/grp/const" "#!/bin/bash"
    test_write_fixture_file "cmd/grp/notes.md" "notes"

    test_write_fixture_file "cmd/grp/nested/main" "#!/bin/bash
${bootstrap}
bach cli::route 'Usage:
  {{CMD}} <command> [<args>...]' \"\$@\""

    test_write_fixture_file "cmd/grp/nested/leaf" "#!/bin/bash
${bootstrap}
bach cli::parse 'Usage:
  {{CMD}} <value>' \"\$@\" || exit 1
${show}"

    mkdir -p "${FIXTURE_DIR}/cmd/grp/broken/sub/deeper"

    # Script without commands root path: only local subcommands, its folder is not scanned
    test_write_fixture_file "standalone/tool" "#!/bin/bash
source '${SCRIPT_DIR}/../bach.sh'
__BACH_CONFIG[libs_local_path_default]='${SCRIPT_DIR}'
local::ping() { # summary: Answer pong
    echo pong
}
bach cli::route 'Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}

Arguments:
  <command>  Command [choices: {{COMMAND_CHOICES}}]' \"\$@\""
    test_write_fixture_file "standalone/other" "#!/bin/bash
echo other"
}

test_re_sourcing_prevention() {
    bach::assert::section "Test re-sourcing prevention"
    local functions=(
        bach::cli::config::name
        bach::cli::config::commands_root_path
        bach::cli::config::script_extensions
        bach::cli::config::command_directory_main_file_root_name
        bach::cli::config::exclude_list
        bach::cli::get_subcommands
        bach::cli::parse
        bach::cli::route
    )
    local func
    for func in "${functions[@]}"; do
        declare -F "$func" &>/dev/null
        bach::assert::contains "$?" "0" "${func} exists after first source"
    done
    source "${SCRIPT_DIR}/cli.sh"
    bach::assert::contains "$?" "0" "Sourcing the library again succeeds"
}

test_config() {
    bach::assert::section "Test configuration"
    bach::assert::contains "${__BACH_CLI_CONFIG[command_directory_main_file_root_name]}" "main" "Default main script name"
    bach::assert::contains "${__BACH_CLI_CONFIG[local_commands_prefix]}" "local::" "Default local commands prefix"

    bach::cli::config::name "tool" 2>/dev/null
    bach::assert::contains "${__BACH_CLI_CONFIG[name]}" "tool" "Name is set"
    bach::cli::config::name "" 2>/dev/null
    bach::assert::contains "$?" "1" "Empty name is refused"

    bach::cli::config::commands_root_path "${FIXTURE_DIR}/cmd/../cmd" 2>/dev/null
    bach::assert::contains "${__BACH_CLI_CONFIG[commands_root_path]}" "${FIXTURE_DIR}/cmd" "Commands root path is set"
    bach::cli::config::commands_root_path "${FIXTURE_DIR}/missing" 2>/dev/null
    bach::assert::contains "$?" "1" "Missing commands root path is refused"

    bach::cli::config::command_directory_main_file_root_name "" 2>/dev/null
    bach::assert::contains "$?" "1" "Empty main script name is refused"
    bach::assert::contains "${__BACH_CLI_CONFIG[command_directory_main_file_root_name]}" "main" "Main script name is kept"

    bach::cli::config::exclude_list "a,b" 2>/dev/null
    bach::assert::contains "${__BACH_CLI_CONFIG[exclude_list]}" "a,b" "Exclude list is set"
    bach::cli::config::exclude_list "" 2>/dev/null

    bach::cli::config::script_extensions ",.sh,.bash" 2>/dev/null
    bach::assert::contains "${__BACH_CLI_CONFIG[commands_scripts_extensions]}" ",.sh,.bash" "Script extensions are set"
    bach::cli::config::script_extensions ",.sh," 2>/dev/null
}

test_get_subcommands() {
    bach::assert::section "Test get_subcommands"
    local output
    output="$(bach::cli::get_subcommands "${FIXTURE_DIR}/cmd/grp" "const,*.md" 2>/dev/null | sort | tr '\n' ' ')"
    bach::assert::contains "$output" "broken sub" "A folder without main script is expanded"
    bach::assert::contains "$output" "nested " "A folder with a main script is a subcommand"
    bach::assert::contains "$output" "sub " "A .sh script is a subcommand, without its extension"
    bach::assert::not_contains "$output" "const" "Excluded file is not a subcommand"
    bach::assert::not_contains "$output" "notes" "Excluded glob is not a subcommand"
    bach::assert::not_contains "$output" "/" "No path is printed"

    output="$(bach::cli::get_subcommands "${FIXTURE_DIR}/cmd" "c*" 2>/dev/null | tr '\n' ' ')"
    bach::assert::contains "$output" "greet" "Patterns match the file names, not the folders of their path"

    bach::cli::get_subcommands "${FIXTURE_DIR}/missing" "" 2>/dev/null
    bach::assert::contains "$?" "1" "Missing folder is an error"
}

test_parse() {
    bach::assert::section "Test parse"
    local output
    output="$("${FIXTURE_DIR}/cmd/greet" Ada --lang=fr 2>&1)"
    bach::assert::contains "$?" "0" "Arguments matching the specification are parsed"
    bach::assert::contains "$output" "<name>=Ada" "Argument value"
    bach::assert::contains "$output" "lang=fr" "Option value"
    bach::assert::contains "$output" "greet=true" "The command words are parsed as commands"
    bach::assert::not_contains "$output" "command not found" "Inherited bach functions do not break the libraries loading"

    output="$("${FIXTURE_DIR}/cmd/greet" --help 2>&1)"
    bach::assert::contains "$output" "app greet [--lang=<lang>] <name>" "{{CMD}} is the full command"
    bach::assert::contains "$("${FIXTURE_DIR}/cmd/greet" --version 2>&1)" "1.2.3" "Version"

    output="$("${FIXTURE_DIR}/cmd/greet" Ada --lang=de 2>&1)"
    bach::assert::contains "$?" "1" "Value not allowed is an error"
    bach::assert::contains "$output" "not allowed" "The error is logged"

    output="$("${FIXTURE_DIR}/cmd/grp/sub.sh" --help 2>&1)"
    bach::assert::contains "$output" "app grp sub [--flag]" "The script extension is not a command word"
    output="$("${FIXTURE_DIR}/cmd/grp/nested/leaf" 42 2>&1)"
    bach::assert::contains "$output" "<value>=42" "Nested command run directly"
}

test_route() {
    bach::assert::section "Test route"
    local output
    output="$("${FIXTURE_DIR}/app" 2>&1)"
    bach::assert::contains "$output" "App." "Without arguments, the help is printed"
    bach::assert::contains "$output" "  greet  Greet someone" "{{COMMANDS}} lists the subcommands and their summary"
    bach::assert::contains "$output" "[choices: greet, grp]" "{{COMMAND_CHOICES}} lists the subcommands"
    bach::assert::contains "$("${FIXTURE_DIR}/app" --version 2>&1)" "9.9.9" "Version of the group"

    output="$("${FIXTURE_DIR}/app" --verbose greet Ada --lang=fr 2>&1)"
    bach::assert::contains "$output" "hook verbose=true" "The group options hook is called with the group options"
    bach::assert::contains "$output" "<name>=Ada" "The subcommand script is run with its arguments"
    bach::assert::contains "$output" "lang=fr" "Options after the subcommand belong to the subcommand"

    bach::assert::contains "$("${FIXTURE_DIR}/app" greet --help 2>&1)" "Greet." "Help after the subcommand is the subcommand help"
    bach::assert::contains "$("${FIXTURE_DIR}/app" -- greet Bob 2>&1)" "<name>=Bob" "-- before the subcommand is ignored"

    output="$("${FIXTURE_DIR}/app" deploy 2>&1)"
    bach::assert::contains "$?" "1" "Unknown subcommand is an error"
    bach::assert::contains "$output" "Value 'deploy' is not allowed for <command>" "Unknown subcommand error is logged"

    output="$("${FIXTURE_DIR}/app" grp 2>&1)"
    bach::assert::contains "$output" "  hello   Say hello locally" "Local functions are listed with their summary"
    bach::assert::contains "$output" "  sub     Sub command" "Scripts with an extension are listed"
    bach::assert::not_contains "$output" "  main" "The main script is not a subcommand"
    bach::assert::not_contains "$output" "const" "Excluded files are not listed"

    output="$("${FIXTURE_DIR}/app" grp hello --loud 2>&1)"
    bach::assert::contains "$output" "loud=true" "A local function is run as a subcommand"
    bach::assert::contains "$output" "hello=true" "The local subcommand name is a command word"
    bach::assert::contains "$("${FIXTURE_DIR}/app" grp hello --help 2>&1)" "app grp hello [--loud]" "{{CMD}} of a local subcommand"

    output="$("${FIXTURE_DIR}/app" grp sub --flag a b 2>&1)"
    bach::assert::contains "$output" "<item>=a b" "A .sh script is run as a subcommand"
    output="$("${FIXTURE_DIR}/app" grp nested leaf 7 2>&1)"
    bach::assert::contains "$output" "<value>=7" "Nested groups are routed"

    output="$("${FIXTURE_DIR}/standalone/tool" 2>&1)"
    bach::assert::contains "$output" "tool <command>" "Without CLI name, {{CMD}} is the script name"
    bach::assert::contains "$output" "[choices: ping]" "Without commands root path, only local subcommands are listed"
    bach::assert::contains "$("${FIXTURE_DIR}/standalone/tool" ping 2>&1)" "pong" "Local subcommand of a standalone script"
    "${FIXTURE_DIR}/standalone/tool" other &>/dev/null
    bach::assert::contains "$?" "1" "Without commands root path, the scripts of the folder are not subcommands"

    output="$("${FIXTURE_DIR}/app" grp broken 2>&1)"
    bach::assert::contains "$?" "1" "Subcommand without script is an error"
    bach::assert::contains "$output" "has no executable script" "Subcommand without script error is logged"
}

main() {
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

    source "${SCRIPT_DIR}/assert.sh"
    source "${SCRIPT_DIR}/../bach.sh"
    __BACH_CONFIG["libs_local_path_default"]="${SCRIPT_DIR}"
    __BACH_CONFIG["log_level"]="warning"
    source "${SCRIPT_DIR}/cli.sh"

    printf '%b\n' "${YELLOW}Running bach::cli tests...${RESET}"

    test_create_fixture
    trap 'rm -rf "$FIXTURE_DIR"' EXIT

    test_re_sourcing_prevention
    test_config
    test_get_subcommands
    test_parse
    test_route

    bach::assert::print_test_summary
    exit $?
}

main "$@"
