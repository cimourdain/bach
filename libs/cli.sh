#!/bin/bash

################################################################################
# CLI Helpers
################################################################################
# Description:
#   Build folder based command line clients: each command is a script, each
#   folder with a main script is a group of commands. Commands describe their
#   arguments with a docopt specification (parse_args library): help, version,
#   arguments parsing and routing to the subcommands.
#
# Usage:
#   source /path/to/bach.sh
#   bach cli::config::name "mycli"
#   bach cli::config::commands_root_path "/path/to/mycli/cmd"
#   bach cli::parse "$spec" "$@"     # in a command script
#   bach cli::route "$spec" "$@"     # in a group script (main)
#
# Dependencies:
#   - bash 4.0+
#   - bach function (bach.sh)
#   - parse_args library (docopt specifications)
#   - log library
#
# Author: BACHCLI Project
# Version: 2.0.0
################################################################################

# Prevent re-sourcing if functions already declared
if declare -F bach::cli::config::name &>/dev/null && \
   declare -F bach::cli::config::commands_root_path &>/dev/null && \
   declare -F bach::cli::config::script_extensions &>/dev/null && \
   declare -F bach::cli::config::command_directory_main_file_root_name &>/dev/null && \
   declare -F bach::cli::config::exclude_list &>/dev/null && \
   declare -F bach::cli::get_subcommands &>/dev/null && \
   declare -F bach::cli::parse &>/dev/null && \
   declare -F bach::cli::route &>/dev/null; then
    return 0
fi

if ! declare -p __BACH_CLI_CONFIG &>/dev/null; then
    declare -gA __BACH_CLI_CONFIG=()
fi
# Default values of the configuration keys not set yet
declare -A __bach_cli_config_defaults=(
    [name]=""                                  # Name of the CLI ({{CMD}} first word), default: name of the executed script
    [commands_root_path]=""                    # Folder of the commands: the command words are the path relative to it
    [commands_scripts_extensions]=",.sh,"      # Extensions of the command scripts ("" = no extension)
    [command_directory_main_file_root_name]="main" # Name (without extension) of the main script of a group folder
    [exclude_list]=""                          # Comma separated patterns excluded from the subcommands discovery
    [local_commands_prefix]="local::"          # Prefix of the functions run as subcommands by cli::route
    [group_options_hook]="cli::on_group_options" # Function called by cli::route after parsing the group options
    [group_args_global_var_name]="__BACH_CLI_GROUP_ARGS" # Associative array receiving the group parsed options
    [summary_marker]="# summary:"              # Comment giving the summary of a command in {{COMMANDS}}
)
for __bach_cli_config_key in "${!__bach_cli_config_defaults[@]}"; do
    [[ -v "__BACH_CLI_CONFIG[$__bach_cli_config_key]" ]] || \
        __BACH_CLI_CONFIG["$__bach_cli_config_key"]="${__bach_cli_config_defaults[$__bach_cli_config_key]}"
done
unset __bach_cli_config_defaults __bach_cli_config_key

# Command words added by cli::route while a local subcommand function runs (private)
declare -g __BACH_CLI_LOCAL_WORDS="${__BACH_CLI_LOCAL_WORDS:-}"

################################################################################
# Set the name of the CLI, first word of the {{CMD}} placeholder
# Arguments:
#   $1 - name: Name of the CLI (e.g. "mycli")
# Globals:
#   __BACH_CLI_CONFIG[name] - Updated
# Returns:
#   0 on success, 1 if the name is empty
################################################################################
bach::cli::config::name() {
    local name="${1:-""}"
    if [[ -z "$name" ]]; then
        bach log --error "The CLI name cannot be empty"
        return 1
    fi
    __BACH_CLI_CONFIG["name"]="$name"
    bach log --debug "CLI name set to: ${name}"
}
export -f bach::cli::config::name

################################################################################
# Set the folder of the commands of the CLI
# The command words of a script are its path relative to this folder
# (cmd/notes/add -> "notes add"). A script outside of it (the entry point of the
# CLI) has no command words and its subcommands are the ones of this folder.
# Arguments:
#   $1 - path: Folder of the commands
# Globals:
#   __BACH_CLI_CONFIG[commands_root_path] - Updated (absolute path)
# Returns:
#   0 on success, 1 if the folder does not exist
################################################################################
bach::cli::config::commands_root_path() {
    local path="${1:-""}"
    if [[ ! -d "$path" ]]; then
        bach log --error "The commands root path is not a directory: ${path}"
        return 1
    fi
    __BACH_CLI_CONFIG["commands_root_path"]="$(readlink -f -- "$path")"
    bach log --debug "Commands root path set to: ${__BACH_CLI_CONFIG["commands_root_path"]}"
}
export -f bach::cli::config::commands_root_path

################################################################################
# Set the extensions of the scripts considered as subcommands
# Arguments:
#   $1 - extensions: Comma separated list of extensions, an empty item stands for
#        scripts without extension (default: ",.sh,")
# Globals:
#   __BACH_CLI_CONFIG[commands_scripts_extensions] - Updated
# Returns:
#   0 always
################################################################################
bach::cli::config::script_extensions() {
    local script_extensions_comma_separated_string
    script_extensions_comma_separated_string="${1:-""}"
    __BACH_CLI_CONFIG["commands_scripts_extensions"]="${script_extensions_comma_separated_string}"

    bach log --debug "Script extensions set to: ${script_extensions_comma_separated_string}"
}
export -f bach::cli::config::script_extensions

################################################################################
# Set the name (without extension) of the main script of a command directory
# Arguments:
#   $1 - name: Main file root name (e.g. "main" for main or main.sh)
# Globals:
#   __BACH_CLI_CONFIG[command_directory_main_file_root_name] - Updated
# Returns:
#   0 on success, 1 if the name is empty
################################################################################
bach::cli::config::command_directory_main_file_root_name() {
    local command_directory_main_file_root_name
    command_directory_main_file_root_name="${1:-""}"

    if [[ -z "$command_directory_main_file_root_name" ]]; then
        bach log --error "Command directory main file root name cannot be empty"
        return 1
    fi
    __BACH_CLI_CONFIG["command_directory_main_file_root_name"]="${command_directory_main_file_root_name}"

    bach log --debug "Command directory main file root name set to: ${command_directory_main_file_root_name}"
}
export -f bach::cli::config::command_directory_main_file_root_name

################################################################################
# Set the list of files and directories excluded from subcommands discovery
# Arguments:
#   $1 - exclude_list: Comma separated list of patterns matched against the file
#        names (e.g. "const,*.md") (default: "")
# Globals:
#   __BACH_CLI_CONFIG[exclude_list] - Updated
# Returns:
#   0 always
################################################################################
bach::cli::config::exclude_list() {
    local exclude_list_comma_separated_string
    exclude_list_comma_separated_string="${1:-""}"
    __BACH_CLI_CONFIG["exclude_list"]="${exclude_list_comma_separated_string}"

    bach log --debug "Exclude list set to: ${exclude_list_comma_separated_string}"
}
export -f bach::cli::config::exclude_list

################################################################################
# Check if an item matches an exclusion pattern (private)
# Arguments:
#   $1 - item: Path of the item
#   $@ - patterns: Exclusion glob patterns (matched against the item name, or its full path)
# Returns:
#   0 if the item is excluded, 1 otherwise
################################################################################
bach::cli::__private::is_excluded() {
    local item="$1"
    local item_name
    item_name="$(basename -- "$item")"
    shift
    local -a exclude_array=("$@")

    local pattern
    for pattern in "${exclude_array[@]}"; do
        [[ -n "$pattern" ]] || continue
        # shellcheck disable=SC2053 # The pattern is a glob
        if [[ "$item_name" == $pattern ]] || [[ "$item" == $pattern ]]; then
            return 0
        fi
    done
    return 1
}

################################################################################
# Get the exclusion patterns as a list (private)
# Arguments:
#   $1 - exclude_list: Comma separated patterns (default: configured exclude list)
# Globals:
#   __BACH_CLI_CONFIG[exclude_list] - Default value
# Outputs:
#   Space separated patterns
# Returns:
#   0 always
################################################################################
bach::cli::__private::get_exclude_list_array() {
    local exclude_list_comma_separated_string_default
    exclude_list_comma_separated_string_default="${__BACH_CLI_CONFIG[exclude_list]}"

    local exclude_list_comma_separated_string="${1:-$exclude_list_comma_separated_string_default}"
    IFS=',' read -ra exclude_array <<< "$exclude_list_comma_separated_string"
    echo "${exclude_array[@]}"
}


################################################################################
# Find the executable script matching a path, trying each allowed extension (private)
# Arguments:
#   $1 - path: Script path without extension
#   $2 - extensions: Comma separated extensions (default: configured extensions)
# Globals:
#   __BACH_CLI_CONFIG[commands_scripts_extensions] - Default value
# Outputs:
#   The path of the executable script, or an empty string
# Returns:
#   0 if a script is found, 1 otherwise
################################################################################
bach::cli::__private::get_valid_subcommand_script_path() {
    local path="$1"

    local allowed_extensions_comma_separated_string_default
    allowed_extensions_comma_separated_string_default="${__BACH_CLI_CONFIG[commands_scripts_extensions]}"

    local allowed_extensions_comma_separated_string
    allowed_extensions_comma_separated_string="${2:-$allowed_extensions_comma_separated_string_default}"
    IFS=',' read -ra allowed_extensions_array <<< "$allowed_extensions_comma_separated_string"

    local path_with_extension
    for ext in "${allowed_extensions_array[@]}"; do
        path_with_extension="${path}${ext}"
        if [[ -f "$path_with_extension" && -x "$path_with_extension" ]]; then
            echo "$path_with_extension"
            return 0
        fi
    done

    echo ""
    return 1
}


# Check if directory has an executable main script (private)
#
# Dependencies:
#   - __BACH_CLI_CONFIG[command_directory_main_file_root_name]
#   - bach::remove_trailing_slashes (from bach.sh)
#
# Arguments:
#   $1: Directory path
# Returns:
#   0 if has executable main, 1 otherwise
bach::cli::__private::get_directory_main_script_path() {
    local dir
    dir="$1"
    dir=$(bach::remove_trailing_slashes "$dir")

    local main_filenames_without_ext=${__BACH_CLI_CONFIG[command_directory_main_file_root_name]}

    local path_with_extension
    path_with_extension=$(bach::cli::__private::get_valid_subcommand_script_path "${dir}/${main_filenames_without_ext}")
    if [[ -n "$path_with_extension" ]]; then
        echo "$path_with_extension"
        return 0
    fi

    echo ""
    return 1
}

# Get list of available subcommands in a directory
# Arguments:
#   $1: Base directory to search
#   $2: Comma-separated list of excluded files/patterns
# Returns:
#   Prints newline-separated list of subcommand names
bach::cli::__private::get_available_subcommands() {
    local base_dir="$1"
    local exclude_list="$2"

    [[ ! -d "$base_dir" ]] && return

    # Setup exclusion list
    local -a exclude_array=()
    if [[ -n "$exclude_list" ]]; then
        IFS=',' read -ra exclude_array <<< "$exclude_list"
    fi
    exclude_array+=("const.sh" "*.sh~" "*.swp" "main.sh")

    local -a subcommands=()

    for item in "$base_dir"/*; do
        [[ ! -e "$item" ]] && continue
        bach::cli::__private::is_excluded "$item" "${exclude_array[@]}" && continue

        local item_name=$(basename "$item")

        # Check if it's a directory
        if [[ -d "$item" ]]; then
            # Include directory if it has main.sh or if it contains any subcommands
            if bach::cli::__private::get_directory_main_script_path "$item" >/dev/null; then
                subcommands+=("${item_name}")
            else
                # Check if directory contains any executable files or subdirectories
                local has_content=false
                for subitem in "$item"/*; do
                    [[ ! -e "$subitem" ]] && continue
                    if [[ -d "$subitem" ]] || [[ -f "$subitem" && -x "$subitem" ]]; then
                        has_content=true
                        break
                    fi
                done
                if [[ "$has_content" == "true" ]]; then
                    subcommands+=("${item_name}")
                fi
            fi
        # Check if it's an executable .sh file
        elif [[ -f "$item" && -x "$item" && "$item_name" == *.sh ]]; then
            subcommands+=("${item_name%.sh}")
        # Check if it's an executable file without extension
        elif [[ -f "$item" && -x "$item" && "$item_name" != *.* ]]; then
            subcommands+=("${item_name}")
        fi
    done

    # Output subcommands, one per line
    for cmd in "${subcommands[@]}"; do
        echo "$cmd"
    done
}

# Get expanded list of subcommands (PUBLIC API)
# Arguments:
#   $1: Script directory
#   $2: Comma-separated exclude list
# Returns:
#   Prints newline-separated list of expanded subcommands (includes nested like "stwo foo")
bach::cli::get_subcommands() {
    local script_dir="$1"
    if [[ ! -d "$script_dir" ]]; then
        bach log --error "Provided script directory does not exist: ${script_dir}"
        return 1
    fi

    local exclude_list
    exclude_list="$2"
    if [[ -n "$exclude_list" ]]; then
        exclude_list="${exclude_list},${__BACH_CLI_CONFIG[exclude_list]}"
    else
        exclude_list="${__BACH_CLI_CONFIG[exclude_list]}"
    fi
    bach log --verbose "Get subcommands for directory: ${script_dir}"
    bach log --verbose --delimiter="," "exclude_list" "${exclude_list}"

    # Get base subcommands
    local -a subcommands=()
    while IFS= read -r cmd; do
        [[ -n "$cmd" ]] && subcommands+=("$cmd")
    done < <(bach::cli::__private::get_available_subcommands "$script_dir" "$exclude_list")
    bach log --verbose --array-ref=subcommands "subcommands"

    # Expand nested subcommands
    local -a expanded_subcommands=()
    for subcmd in "${subcommands[@]}"; do
        local subcmd_path="$script_dir/$subcmd"

        # Check if it's a directory
        if [[ ! -d "$subcmd_path" ]]; then
            expanded_subcommands+=("$subcmd")
            continue
        fi

        # Check if directory has main.sh
        if bach::cli::__private::get_directory_main_script_path "$subcmd_path" >/dev/null; then
            expanded_subcommands+=("$subcmd")
            continue
        fi

        # Directory without main.sh - expand its subcommands
        local -a nested_subcommands=()
        while IFS= read -r nested_cmd; do
            [[ -n "$nested_cmd" ]] && nested_subcommands+=("$nested_cmd")
        done < <(bach::cli::__private::get_available_subcommands "$subcmd_path" "$exclude_list")

        for nested in "${nested_subcommands[@]}"; do
            expanded_subcommands+=("$subcmd $nested")
        done
    done

    # Output expanded subcommands, one per line
    for cmd in "${expanded_subcommands[@]}"; do
        echo "$cmd"
    done
}

# Export only public function
export -f bach::cli::get_subcommands


################################################################################
# Find the script calling the cli functions: the file defining the first function
# of the call stack that is not a bach function (private)
# Outputs:
#   __BACH_CLI_RET - Absolute path of the script
# Returns:
#   0 always
################################################################################
bach::cli::__private::caller_script() {
    local i
    __BACH_CLI_RET=""
    for ((i = 1; i < ${#FUNCNAME[@]}; i++)); do
        [[ "${FUNCNAME[i]}" == "bach" || "${FUNCNAME[i]}" == bach::* ]] && continue
        __BACH_CLI_RET="$(readlink -f -- "${BASH_SOURCE[i]}")"
        return 0
    done
    __BACH_CLI_RET="$(readlink -f -- "$0")"
}

################################################################################
# Remove the allowed script extension of a file name (private)
# Arguments:
#   $1 - name: File name
# Outputs:
#   The name without its extension
################################################################################
bach::cli::__private::strip_extension() {
    local name="$1" ext
    local -a extensions=()
    IFS=',' read -ra extensions <<< "${__BACH_CLI_CONFIG[commands_scripts_extensions]}"
    for ext in "${extensions[@]}"; do
        if [[ -n "$ext" && "$name" == *"$ext" ]]; then
            printf '%s' "${name%"$ext"}"
            return 0
        fi
    done
    printf '%s' "$name"
}

################################################################################
# Load the context of the calling command (private)
# Arguments:
#   None
# Globals:
#   __BACH_CLI_CONTEXT - Set: script, subcommands_dir (empty without commands root
#                        path), words (space separated), cmd
#   __BACH_CLI_LOCAL_WORDS - Read: words added while a local subcommand runs
# Returns:
#   0 always
################################################################################
bach::cli::__private::load_context() {
    bach::cli::__private::caller_script
    local script="$__BACH_CLI_RET"
    local root="${__BACH_CLI_CONFIG[commands_root_path]}"
    local main_name="${__BACH_CLI_CONFIG[command_directory_main_file_root_name]}"
    local -a words=()

    # Without commands folder, a script has no folder subcommands (only local ones)
    declare -gA __BACH_CLI_CONTEXT=([script]="$script" [subcommands_dir]="")
    if [[ -n "$root" && "$script" == "${root}/"* ]]; then
        __BACH_CLI_CONTEXT[subcommands_dir]="$(dirname -- "$script")"
        IFS='/' read -ra words <<< "${script#"${root}/"}"
        words[-1]="$(bach::cli::__private::strip_extension "${words[-1]}")"
        [[ "${words[-1]}" == "$main_name" ]] && unset 'words[-1]'
    elif [[ -n "$root" ]]; then
        __BACH_CLI_CONTEXT[subcommands_dir]="$root"
    fi
    # shellcheck disable=SC2206
    [[ -n "$__BACH_CLI_LOCAL_WORDS" ]] && words+=($__BACH_CLI_LOCAL_WORDS)

    local name="${__BACH_CLI_CONFIG[name]}"
    [[ -n "$name" ]] || name="$(bach::cli::__private::strip_extension "$(basename -- "$0")")"
    __BACH_CLI_CONTEXT[words]="${words[*]}"
    __BACH_CLI_CONTEXT[cmd]="${name}${words[*]:+ ${words[*]}}"
}

################################################################################
# Get the script run for a subcommand: <name> script or <name>/main script (private)
# Arguments:
#   $1 - name: Subcommand name
# Globals:
#   __BACH_CLI_CONTEXT[subcommands_dir] - Folder of the subcommands
# Outputs:
#   The path of the script, empty if none
# Returns:
#   0 if a script is found, 1 otherwise
################################################################################
bach::cli::__private::subcommand_script() {
    [[ -n "${__BACH_CLI_CONTEXT[subcommands_dir]}" ]] || return 1
    local path="${__BACH_CLI_CONTEXT[subcommands_dir]}/$1"
    if [[ -d "$path" ]]; then
        bach::cli::__private::get_directory_main_script_path "$path"
        return $?
    fi
    bach::cli::__private::get_valid_subcommand_script_path "$path"
}

################################################################################
# List the subcommands of the calling command: the scripts and the folders of its
# subcommands folder, then its local subcommand functions (private)
# Outputs:
#   One subcommand name per line
################################################################################
bach::cli::__private::subcommands() {
    local prefix="${__BACH_CLI_CONFIG[local_commands_prefix]}" function_name
    local main_name="${__BACH_CLI_CONFIG[command_directory_main_file_root_name]}"
    # The main script of a group is the group itself, not one of its subcommands
    # Only the first word of the nested subcommands ("tools build"): cli::route runs one level
    [[ -n "${__BACH_CLI_CONTEXT[subcommands_dir]}" ]] && bach::cli::get_subcommands "${__BACH_CLI_CONTEXT[subcommands_dir]}" "${main_name},${main_name}.*" \
        | cut -d' ' -f1 | sort -u
    while read -r _ _ function_name; do
        [[ "$function_name" == "$prefix"* ]] && printf '%s\n' "${function_name#"$prefix"}"
    done < <(declare -F)
}

################################################################################
# Get the summary of a subcommand: the text following the summary marker
# ("# summary:") in its script, or on the line declaring its local function (private)
# Arguments:
#   $1 - name: Subcommand name
# Outputs:
#   The summary, empty if none
################################################################################
bach::cli::__private::summary() {
    local name="$1" marker="${__BACH_CLI_CONFIG[summary_marker]}" line="" file
    local function_name="${__BACH_CLI_CONFIG[local_commands_prefix]}${name}"
    if declare -F "$function_name" &>/dev/null; then
        line="$(grep -m1 -F "${function_name}()" "${__BACH_CLI_CONTEXT[script]}" | grep -F "$marker")"
    elif file="$(bach::cli::__private::subcommand_script "$name")"; then
        line="$(grep -m1 "^${marker}" "$file")"
    fi
    [[ "$line" == *"$marker"* ]] || return 0
    line="${line#*"$marker"}"
    printf '%s' "${line# }"
}

################################################################################
# Replace the placeholders of a specification (private)
#   {{CMD}}              Full command (e.g. "mycli notes add")
#   {{COMMANDS}}         Subcommands with their summary, one per line
#   {{COMMAND_CHOICES}}  Subcommands, comma separated
# Arguments:
#   $1 - spec: docopt specification
# Globals:
#   __BACH_CLI_CONTEXT - Context of the calling command
# Outputs:
#   The resolved specification
################################################################################
bach::cli::__private::resolve_spec() {
    local spec="$1"
    spec="${spec//\{\{CMD\}\}/${__BACH_CLI_CONTEXT[cmd]}}"
    if [[ "$spec" == *"{{COMMAND"* ]]; then
        local -a names=()
        mapfile -t names < <(bach::cli::__private::subcommands)
        local name width=0 commands="" choices=""
        for name in "${names[@]}"; do (( ${#name} > width )) && width=${#name}; done
        for name in "${names[@]}"; do
            commands+="$(printf "  %-$((width + 2))s%s" "$name" "$(bach::cli::__private::summary "$name")")"
            commands="${commands%"${commands##*[![:space:]]}"}"$'\n'
            choices+="${choices:+, }${name}"
        done
        spec="${spec//\{\{COMMANDS\}\}/${commands%$'\n'}}"
        spec="${spec//\{\{COMMAND_CHOICES\}\}/$choices}"
    fi
    printf '%s' "$spec"
}

################################################################################
# Parse the arguments of a command against its docopt specification
# The command words of the calling script ("notes add" for cmd/notes/add) are
# prepended to the arguments: the usage patterns are written with the full command,
# with the {{CMD}} placeholder ("{{CMD}} <text>..."). The parsing is thus the same
# when the script is run by its group or directly.
# Placeholders: {{CMD}}, {{COMMANDS}}, {{COMMAND_CHOICES}} (see cli::route).
# -h/--help and -v/--version print the help or the version, then exit.
# Arguments:
#   $1 - spec: docopt specification (see the parse_args library)
#   $@ - Command arguments
# Globals:
#   __BACH_PARSED_ARGS - Parsed arguments (see the parse_args library)
# Returns:
#   0 on success, 1 when the arguments do not match the specification
################################################################################
bach::cli::parse() {
    local spec="${1:-""}"
    shift
    bach::cli::__private::load_context
    local -a words=()
    read -ra words <<< "${__BACH_CLI_CONTEXT[words]}"
    spec="$(bach::cli::__private::resolve_spec "$spec")"
    bach log --debug "Parse arguments of '${__BACH_CLI_CONTEXT[cmd]}': $*"
    bach parse_args::from_spec "$spec" "${words[@]}" "$@"
}
export -f bach::cli::parse

################################################################################
# Split the arguments of a group: its options and the subcommand name, then the
# arguments of the subcommand (private)
# Arguments:
#   $@ - Group arguments
# Outputs:
#   __BACH_CLI_GROUP_PART, __BACH_CLI_SUBCOMMAND_PART - Arrays (set)
################################################################################
bach::cli::__private::split_group_args() {
    declare -ga __BACH_CLI_GROUP_PART=() __BACH_CLI_SUBCOMMAND_PART=()
    while [[ $# -gt 0 && "$1" == -* && "$1" != "--" ]]; do
        __BACH_CLI_GROUP_PART+=("$1")
        shift
    done
    [[ "${1:-}" == "--" ]] && shift
    if [[ $# -gt 0 ]]; then
        __BACH_CLI_GROUP_PART+=("$1")
        shift
    fi
    __BACH_CLI_SUBCOMMAND_PART=("$@")
}

################################################################################
# Run a local subcommand function, with its name added to the command words (private)
# Arguments:
#   $1 - name: Subcommand name
#   $@ - Subcommand arguments
# Returns:
#   The function exit status
################################################################################
bach::cli::__private::run_local_subcommand() {
    local name="$1" status
    shift
    local previous_words="$__BACH_CLI_LOCAL_WORDS"
    __BACH_CLI_LOCAL_WORDS="${previous_words:+${previous_words} }${name}"
    bach log --debug "Run local subcommand ${__BACH_CLI_CONFIG[local_commands_prefix]}${name} $*"
    "${__BACH_CLI_CONFIG[local_commands_prefix]}${name}" "$@"
    status=$?
    __BACH_CLI_LOCAL_WORDS="$previous_words"
    return "$status"
}

################################################################################
# Run a group command: parse its options and the subcommand name, then run the
# subcommand with the remaining arguments
#
# docopt matches all the arguments, while the ones following the subcommand name
# belong to the subcommand: the arguments are split at the first one that is not an
# option ("options first"). The group options and the subcommand name are parsed
# with the group specification (help, version, allowed subcommands), whose usage
# names the subcommand <command>:
#   {{CMD}} [--verbose] <command> [<args>...]
# Without arguments, the help is printed.
# Then the group options are copied in __BACH_CLI_GROUP_ARGS, the hook function
# cli::on_group_options is called when declared, and the subcommand runs:
#   - a local::<name> function of the process,
#   - else the <name> script or the <name>/main script of the subcommands folder
#     (the folder of the calling script, or the commands root path for the entry
#     point of the CLI), executed (exec). Without commands root path configured,
#     only local subcommands are run.
# Arguments:
#   $1 - spec: docopt specification of the group
#   $@ - Group arguments
# Globals:
#   __BACH_CLI_GROUP_ARGS - Associative array, copy of the group parsed options (set)
# Returns:
#   The subcommand exit status, 1 when the arguments do not match the specification
#   or when the subcommand has no script
################################################################################
bach::cli::route() {
    local spec="${1:-""}"
    shift
    [[ $# -eq 0 ]] && set -- --help

    bach::cli::__private::split_group_args "$@"
    local -a subcommand_args=("${__BACH_CLI_SUBCOMMAND_PART[@]}")
    bach::cli::parse "$spec" "${__BACH_CLI_GROUP_PART[@]}" || return 1

    local group_args_name="${__BACH_CLI_CONFIG[group_args_global_var_name]}" key
    declare -n parsed_args_ref="${__BACH_PARSE_ARGS_CONFIG[parsed_args_var_name]}"
    declare -n parsed_ref="${parsed_args_ref[options]}"
    declare -gA "${group_args_name}=()"
    declare -n group_args_ref="$group_args_name"
    for key in "${!parsed_ref[@]}"; do group_args_ref["$key"]="${parsed_ref["$key"]}"; done

    local hook="${__BACH_CLI_CONFIG[group_options_hook]}"
    if [[ -n "$hook" ]] && declare -F "$hook" &>/dev/null; then
        "$hook" || return $?
    fi

    local command="${group_args_ref["<command>"]:-""}"
    if [[ -z "$command" ]]; then
        bach log --error "No subcommand given to '${__BACH_CLI_CONTEXT[cmd]}', see --help"
        return 1
    fi

    if declare -F "${__BACH_CLI_CONFIG[local_commands_prefix]}${command}" &>/dev/null; then
        bach::cli::__private::run_local_subcommand "$command" "${subcommand_args[@]}"
        return $?
    fi

    local script
    if script="$(bach::cli::__private::subcommand_script "$command")"; then
        bach log --debug "Execute ${script} ${subcommand_args[*]}"
        exec "$script" "${subcommand_args[@]}"
    fi
    bach log --error "Subcommand '${command}' of '${__BACH_CLI_CONTEXT[cmd]}' has no executable script in '${__BACH_CLI_CONTEXT[subcommands_dir]}'"
    return 1
}
export -f bach::cli::route
