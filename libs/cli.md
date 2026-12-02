# cli.sh - Command Line Clients

A library to build command line clients whose commands are scripts and folders, described by docopt specifications.

## Overview

The cli library builds folder based command line clients: `cmd/notes/add` is the command `mycli notes add`. Each command describes its arguments with a [docopt specification](parse_args.md#specification-syntax), parsed by the [parse_args](parse_args.md) library: the specification gives the help (`-h`, `--help`), the version (`-v`, `--version`), the validation of the arguments and, for a group of commands, the subcommand to run.

## Features

- ✅ **Folder based commands**: a script is a command, a folder with a `main` script is a group of commands, groups can be nested
- ✅ **docopt specifications**: help, version, arguments parsing, allowed and default values, at every level
- ✅ **Routing**: a group parses its own options and the subcommand name, then runs the subcommand with the remaining arguments
- ✅ **Local subcommands**: functions named `local::<name>` are run as subcommands, without a script
- ✅ **Generated help**: the list of the subcommands, with their summary, is generated in the specification
- ✅ **Two execution modes**: a command script gives the same result when run by its group or directly
- ✅ **Group options hook**: handle the options of a group (e.g. a log level) before its subcommand runs

## Usage Examples

The library relies on the `bach` function to load the [parse_args](parse_args.md) and [log](log.md) libraries. When used standalone, source `bach.sh` before `cli.sh`.

### Parse the Arguments of a Command

`cli::parse` parses the arguments of a command against its specification. In the usage patterns, the command is written <code v-pre>{{CMD}}</code>: it is replaced by the full command (here the script name, see [Command Words](#command-words) for the commands of a folder). The parsed values are read from the [parse_args result](parse_args.md#result).

<!-- args: Ada Linus --lang=fr -->
::: code-group

```bash [With bach]
#!/bin/bash
source lib/bach/bach.sh

SPEC='Greet people.

Usage:
  {{CMD}} [--lang=<lang>] <name>...

Options:
  --lang=<lang>  Language of the greeting [default: en] [choices: en, fr]

Version: 1.0.0
'
bach cli::parse "$SPEC" "$@" || exit 1
declare -n args="${__BACH_PARSED_ARGS[options]}"

for ((i = 0; i < args["<name>,#"]; i++)); do
    [[ "${args[lang]}" == "fr" ]] && echo "Bonjour ${args["<name>,$i"]}" || echo "Hello ${args["<name>,$i"]}"
done
```

```bash [Standalone]
#!/bin/bash
source lib/bach/bach.sh   # cli relies on the `bach` function (parse_args, log)
source my-libs/cli.sh

SPEC='Greet people.

Usage:
  {{CMD}} [--lang=<lang>] <name>...

Options:
  --lang=<lang>  Language of the greeting [default: en] [choices: en, fr]

Version: 1.0.0
'
bach::cli::parse "$SPEC" "$@" || exit 1
declare -n args="${__BACH_PARSED_ARGS[options]}"

for ((i = 0; i < args["<name>,#"]; i++)); do
    [[ "${args[lang]}" == "fr" ]] && echo "Bonjour ${args["<name>,$i"]}" || echo "Hello ${args["<name>,$i"]}"
done
```

:::

::: details Expected output

<pre class="ansi" v-pre><span class="cmd">$ ./my_script.sh Ada Linus --lang=fr</span>
Bonjour Ada
Bonjour Linus</pre>

:::

### Help and Version

`-h`/`--help` print the resolved specification and `-v`/`--version` its `Version:`, then the command exits. Arguments not matching the specification are refused with status `1`.

<!-- args: --help -->
::: code-group

```bash [With bach]
#!/bin/bash
source lib/bach/bach.sh

SPEC='Greet people.

Usage:
  {{CMD}} [--lang=<lang>] <name>...

Options:
  --lang=<lang>  Language of the greeting [default: en] [choices: en, fr]

Version: 1.0.0
'
bach cli::parse "$SPEC" "$@" || exit 1
echo "Not reached when the help is requested"
```

```bash [Standalone]
#!/bin/bash
source lib/bach/bach.sh   # cli relies on the `bach` function (parse_args, log)
source my-libs/cli.sh

SPEC='Greet people.

Usage:
  {{CMD}} [--lang=<lang>] <name>...

Options:
  --lang=<lang>  Language of the greeting [default: en] [choices: en, fr]

Version: 1.0.0
'
bach::cli::parse "$SPEC" "$@" || exit 1
echo "Not reached when the help is requested"
```

:::

::: details Expected output

<pre class="ansi" v-pre><span class="cmd">$ ./my_script.sh --help</span>
Greet people.

Usage:
  my_script [--lang=&lt;lang&gt;] &lt;name&gt;...

Options:
  --lang=&lt;lang&gt;  Language of the greeting [default: en] [choices: en, fr]

Version: 1.0.0</pre>

:::

### Group of Local Subcommands

`cli::route` runs a group command: its usage names the subcommand `<command>`. The arguments are split at the first one that is not an option: the group options and the subcommand name are parsed with the group specification, the following arguments are given to the subcommand. Here the subcommands are `local::<name>` functions, which parse their own arguments with `cli::parse` (their <code v-pre>{{CMD}}</code> ends with the subcommand name).

<!-- args: greet --shout Ada -->
::: code-group

```bash [With bach]
#!/bin/bash
source lib/bach/bach.sh

local::greet() { # summary: Greet someone
    bach cli::parse 'Usage:
  {{CMD}} [--shout] <name>' "$@" || return 1
    declare -n args="${__BACH_PARSED_ARGS[options]}"
    local message="Hello ${args[<name>]}"
    [[ "${args[shout]}" == "true" ]] && message="${message^^}"
    echo "$message"
}

local::date() { # summary: Print the date
    bach cli::parse 'Usage:
  {{CMD}}' "$@" || return 1
    date +%F
}

bach cli::route 'Tools.

Usage:
  {{CMD}} <command> [<args>...]

Arguments:
  <command>  Command to run [choices: {{COMMAND_CHOICES}}]
' "$@"
```

```bash [Standalone]
#!/bin/bash
source lib/bach/bach.sh   # cli relies on the `bach` function (parse_args, log)
source my-libs/cli.sh

local::greet() { # summary: Greet someone
    bach::cli::parse 'Usage:
  {{CMD}} [--shout] <name>' "$@" || return 1
    declare -n args="${__BACH_PARSED_ARGS[options]}"
    local message="Hello ${args[<name>]}"
    [[ "${args[shout]}" == "true" ]] && message="${message^^}"
    echo "$message"
}

local::date() { # summary: Print the date
    bach::cli::parse 'Usage:
  {{CMD}}' "$@" || return 1
    date +%F
}

bach::cli::route 'Tools.

Usage:
  {{CMD}} <command> [<args>...]

Arguments:
  <command>  Command to run [choices: {{COMMAND_CHOICES}}]
' "$@"
```

:::

::: details Expected output

<pre class="ansi" v-pre><span class="cmd">$ ./my_script.sh greet --shout Ada</span>
HELLO ADA</pre>

:::

### Generated List of Subcommands

<code v-pre>{{COMMANDS}}</code> is replaced by the subcommands of the group with their summary: the text following `# summary:` on the line declaring a local function, or at the beginning of a line of a subcommand script. <code v-pre>{{COMMAND_CHOICES}}</code> is replaced by their names, to restrict the allowed values of `<command>`. Without arguments, a group prints its help; an unknown subcommand is refused.

<!-- args: deploy -->
::: code-group

```bash [With bach]
#!/bin/bash
source lib/bach/bach.sh

local::greet() { # summary: Greet someone
    echo "Hello"
}
local::date() { # summary: Print the date
    date +%F
}

SPEC='Tools.

Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}

Arguments:
  <command>  Command to run [choices: {{COMMAND_CHOICES}}]
'
export LOG_LEVEL="info"
bach log --info "Without arguments:"
(bach cli::route "$SPEC")
bach log --info "With the arguments $*:"
bach cli::route "$SPEC" "$@"
echo "exit status: $?"
```

```bash [Standalone]
#!/bin/bash
source lib/bach/bach.sh   # cli relies on the `bach` function (parse_args, log)
source my-libs/cli.sh

local::greet() { # summary: Greet someone
    echo "Hello"
}
local::date() { # summary: Print the date
    date +%F
}

SPEC='Tools.

Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}

Arguments:
  <command>  Command to run [choices: {{COMMAND_CHOICES}}]
'
export LOG_LEVEL="info"
bach log --info "Without arguments:"
(bach::cli::route "$SPEC")
bach log --info "With the arguments $*:"
bach::cli::route "$SPEC" "$@"
echo "exit status: $?"
```

:::

::: details Expected output

<pre class="ansi" v-pre><span class="cmd">$ ./my_script.sh deploy</span>
<span class="c-green">[2026-01-01 12:00:00][INFO][/home/user/project/my_script.sh:24 main]Without arguments:</span>
Tools.

Usage:
  my_script &lt;command&gt; [&lt;args&gt;...]

Commands:
  date   Print the date
  greet  Greet someone

Arguments:
  &lt;command&gt;  Command to run [choices: date, greet]
<span class="c-green">[2026-01-01 12:00:00][INFO][/home/user/project/my_script.sh:26 main]With the arguments deploy:</span>
<span class="c-red">[2026-01-01 12:00:00][ERROR][./lib/bach/parse_args.sh:934 bach::parse_args::__private::docopt_run]Value 'deploy' is not allowed for &lt;command&gt; (allowed: date, greet)</span>
<span class="c-red">[2026-01-01 12:00:00][ERROR][./lib/bach/parse_args.sh:935 bach::parse_args::__private::docopt_run]The arguments do not match the usage:    my_script &lt;command&gt; [&lt;args&gt;...]</span>
exit status: 1</pre>

:::

### Group Options

The options of a group are written before its subcommand. Once they are parsed, `cli::route` copies them in the `__BACH_CLI_GROUP_ARGS` associative array and calls the `cli::on_group_options` function when it is declared: use it to handle them before the subcommand runs. Exported variables are inherited by the subcommand scripts.

<!-- args: --log-level=debug hello -->
::: code-group

```bash [With bach]
#!/bin/bash
source lib/bach/bach.sh

cli::on_group_options() {
    export LOG_LEVEL="${__BACH_CLI_GROUP_ARGS[log-level]}"
}

local::hello() {
    bach log --debug "Running hello"
    echo "Hello"
}

bach cli::route 'Usage:
  {{CMD}} [--log-level=<level>] <command> [<args>...]

Options:
  --log-level=<level>  Log level [default: warning] [choices: debug, info, warning]
' "$@"
```

```bash [Standalone]
#!/bin/bash
source lib/bach/bach.sh   # cli relies on the `bach` function (parse_args, log)
source my-libs/cli.sh

cli::on_group_options() {
    export LOG_LEVEL="${__BACH_CLI_GROUP_ARGS[log-level]}"
}

local::hello() {
    bach log --debug "Running hello"
    echo "Hello"
}

bach::cli::route 'Usage:
  {{CMD}} [--log-level=<level>] <command> [<args>...]

Options:
  --log-level=<level>  Log level [default: warning] [choices: debug, info, warning]
' "$@"
```

:::

::: details Expected output

<pre class="ansi" v-pre><span class="cmd">$ ./my_script.sh --log-level=debug hello</span>
<span class="c-blue">[2026-01-01 12:00:00][DEBUG][./lib/bach/cli.sh:639 bach::cli::__private::run_local_subcommand]Run local subcommand local::hello </span>
<span class="c-blue">[2026-01-01 12:00:00][DEBUG][/home/user/project/my_script.sh:10 local::hello]Running hello</span>
Hello</pre>

:::

### Folder Based Commands

The commands of a CLI are the scripts of a folder, declared with `cli::config::commands_root_path`: `cmd/db/migrate` is the command `<name> db migrate`, where `<name>` is set with `cli::config::name`. The `main` script of a folder is its group command. The entry point of the CLI (outside of the commands folder) routes to the commands of the folder.

Each script loads the configuration (bash cannot export it to the scripts it executes): in a real CLI, put it in a file sourced by every script, see the [demo](#demo). Here the example writes the commands in a `cmd/` folder, then runs `db migrate`.

<!-- args: db migrate --dry-run -->
::: code-group

```bash [With bach]
#!/bin/bash
source lib/bach/bach.sh
SETUP='source lib/bach/bach.sh
bach cli::config::name "app"
bach cli::config::commands_root_path "cmd"'

# Write the commands: cmd/db/main (group) and cmd/db/migrate (command)
mkdir -p cmd/db
cat > cmd/db/main <<EOF
#!/bin/bash
# summary: Manage the database
${SETUP}
bach cli::route 'Usage:
  {{CMD}} <command> [<args>...]' "\$@"
EOF
cat > cmd/db/migrate <<EOF
#!/bin/bash
# summary: Run the migrations
${SETUP}
bach cli::parse 'Usage:
  {{CMD}} [--dry-run]' "\$@" || exit 1
declare -n args="\${__BACH_PARSED_ARGS[options]}"
echo "Migrate (dry run: \${args[dry-run]})"
EOF
chmod +x cmd/db/main cmd/db/migrate

# Entry point: routes to the commands of the cmd/ folder
eval "$SETUP"
bach cli::route 'Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}' "$@"
```

```bash [Standalone]
#!/bin/bash
source lib/bach/bach.sh   # cli relies on the `bach` function (parse_args, log)
source my-libs/cli.sh
SETUP='source lib/bach/bach.sh
source my-libs/cli.sh
bach::cli::config::name "app"
bach::cli::config::commands_root_path "cmd"'

# Write the commands: cmd/db/main (group) and cmd/db/migrate (command)
mkdir -p cmd/db
cat > cmd/db/main <<EOF
#!/bin/bash
# summary: Manage the database
${SETUP}
bach::cli::route 'Usage:
  {{CMD}} <command> [<args>...]' "\$@"
EOF
cat > cmd/db/migrate <<EOF
#!/bin/bash
# summary: Run the migrations
${SETUP}
bach::cli::parse 'Usage:
  {{CMD}} [--dry-run]' "\$@" || exit 1
declare -n args="\${__BACH_PARSED_ARGS[options]}"
echo "Migrate (dry run: \${args[dry-run]})"
EOF
chmod +x cmd/db/main cmd/db/migrate

# Entry point: routes to the commands of the cmd/ folder
eval "$SETUP"
bach::cli::route 'Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}' "$@"
```

:::

::: details Expected output

<pre class="ansi" v-pre><span class="cmd">$ ./my_script.sh db migrate --dry-run</span>
Migrate (dry run: true)</pre>

:::

## Demo

See the [cli demo](https://github.com/cimourdain/bach/blob/main/demo/cli/README.md): a complete command line client with nested groups, local subcommands, a global `--log-level` option and a guided tour.

::: v-pre

## Command Structure

| Item | Convention |
|---|---|
| Command | An executable script of the commands folder: `cmd/greet` or `cmd/greet.sh` is `<name> greet` |
| Group command | A folder with an executable `main` (or `main.sh`) script: `cmd/db/main` is `<name> db` |
| Subcommand of a group | An executable script, or a folder with a `main` script, next to the `main` script of the group |
| Local subcommand | A `local::<name>` function declared in the process running `cli::route` |
| Not a subcommand | Non executable files, the `main` script, and the files matching the exclude list (`cli::config::exclude_list`) |
| Summary | A `# summary: <text>` line in the script, or `# summary: <text>` on the line declaring a local function |

### Command Words

The command words of a script are its path relative to the commands folder (`cli::config::commands_root_path`), without the script extension and without the `main` script name: `cmd/db/migrate` gives `db migrate`, `cmd/db/main` gives `db`. While a local subcommand runs, its name is added: `local::count` of `cmd/notes/main` gives `notes count`. A script outside of the commands folder (the entry point) has no command words.

`cli::parse` prepends the command words to the arguments before parsing them: the usage patterns are thus written with the full command (`{{CMD}}`), and the parsing is the same when the script is run by its group (`app db migrate --dry-run`) or directly (`./cmd/db/migrate --dry-run`). The command words are stored as commands in the result (`db=true`, `migrate=true`).

## Specification Placeholders

| Placeholder | Replaced by | Example |
|---|---|---|
| `{{CMD}}` | The CLI name (`cli::config::name`, default: name of the executed script) followed by the command words | `app db migrate` |
| `{{COMMANDS}}` | The subcommands of a group with their summary, one per line | `  migrate  Run the migrations` |
| `{{COMMAND_CHOICES}}` | The subcommands of a group, comma separated | `migrate, seed` |

The subcommands of a group are the ones of the folder of the calling script (the commands folder for the entry point), then the local subcommand functions. Without commands folder configured (`cli::config::commands_root_path`), a group only has local subcommands.

## Routing Rules

`cli::route` runs the following steps:

1. Without arguments, the help of the group is printed (`--help`).
2. The arguments are split at the first argument that is not an option (a `--` before it is removed). The group options and this argument are parsed with the group specification, whose usage names the subcommand `<command>`; the following arguments belong to the subcommand. A help or version request placed after the subcommand name is thus handled by the subcommand.
3. The group parsed options are copied in the `__BACH_CLI_GROUP_ARGS` associative array, and the `cli::on_group_options` hook function is called when declared. A non zero status of the hook stops the routing.
4. The subcommand runs with its arguments:
   - a `local::<command>` function, in the same process;
   - else the `<command>` script (with an allowed extension) or the `<command>/main` script of the subcommands folder, executed with `exec`.

When the subcommand has no script, an error is logged and `1` is returned.

## Configuration

The configuration is stored in the `__BACH_CLI_CONFIG` associative array. Set it with the `cli::config::*` functions, or directly for the keys without function. Bash cannot export arrays: each script of a CLI sets its configuration.

| Key | Function | Default | Description |
|---|---|---|---|
| `name` | `cli::config::name` | name of the executed script | First word of `{{CMD}}` |
| `commands_root_path` | `cli::config::commands_root_path` | `""` | Folder of the commands, origin of the command words |
| `commands_scripts_extensions` | `cli::config::script_extensions` | `,.sh,` | Extensions of the command scripts, an empty item for no extension |
| `command_directory_main_file_root_name` | `cli::config::command_directory_main_file_root_name` | `main` | Name of the main script of a group folder |
| `exclude_list` | `cli::config::exclude_list` | `""` | Comma separated glob patterns of the files that are not subcommands |
| `local_commands_prefix` | | `local::` | Prefix of the local subcommand functions |
| `group_options_hook` | | `cli::on_group_options` | Function called by `cli::route` after parsing the group options |
| `group_args_global_var_name` | | `__BACH_CLI_GROUP_ARGS` | Associative array receiving the group parsed options |
| `summary_marker` | | `# summary:` | Text introducing the summary of a command |

:::

## API Reference

### bach::cli::parse

Parse the arguments of a command against its docopt specification, with its command words prepended.

**Signature:**
```bash
bach::cli::parse "$spec" "$@"
```

**Parameters:**
- `$1` (spec): The [docopt specification](parse_args.md#specification-syntax), with [placeholders](#specification-placeholders)
- `$@`: Command arguments

**Returns:** `0` on success, `1` when the arguments do not match the specification (the error is logged). With `-h`/`--help` or `-v`/`--version`, the help or the version is printed and the shell exits.

**Side Effects:**
- Fills the parsed arguments variable of the [parse_args](parse_args.md#parsed-arguments-variables) library (`__BACH_PARSED_ARGS` by default)

### bach::cli::route

Run a group command: parse its options and the subcommand name, then run the subcommand with the remaining arguments (see [Routing Rules](#routing-rules)).

**Signature:**
```bash
bach::cli::route "$spec" "$@"
```

**Parameters:**
- `$1` (spec): The docopt specification of the group, whose usage names the subcommand `<command>`
- `$@`: Group arguments

**Returns:** The exit status of a local subcommand; a subcommand script replaces the process. `1` when the arguments do not match the specification, when no subcommand is given, or when the subcommand has no script.

**Side Effects:**
- Sets the `__BACH_CLI_GROUP_ARGS` associative array with the group parsed options
- Calls the `cli::on_group_options` function when declared

### bach::cli::get_subcommands

List the subcommands of a folder: executable scripts (without their `.sh` extension) and folders with a main script. A folder without main script is expanded into its own subcommands (`tools build`).

**Signature:**
```bash
bach::cli::get_subcommands "$directory" "$exclude_list"
```

**Parameters:**
- `$1` (directory): Folder to scan
- `$2` (exclude_list): Comma separated glob patterns matched against the file names, added to the configured exclude list

**Output:** One subcommand per line

**Returns:** `0` on success, `1` if the folder does not exist

### bach::cli::config::name

Set the CLI name, first word of the command in the specifications.

**Signature:** `bach::cli::config::name "$name"`

**Returns:** `0` on success, `1` if the name is empty

### bach::cli::config::commands_root_path

Set the folder of the commands (stored as an absolute path).

**Signature:** `bach::cli::config::commands_root_path "$path"`

**Returns:** `0` on success, `1` if the folder does not exist

### bach::cli::config::script_extensions

Set the extensions of the command scripts, comma separated (an empty item stands for scripts without extension).

**Signature:** `bach::cli::config::script_extensions ",.sh,"`

**Returns:** `0` always

### bach::cli::config::command_directory_main_file_root_name

Set the name (without extension) of the main script of a group folder.

**Signature:** `bach::cli::config::command_directory_main_file_root_name "main"`

**Returns:** `0` on success, `1` if the name is empty

### bach::cli::config::exclude_list

Set the comma separated glob patterns of the files that are not subcommands.

**Signature:** `bach::cli::config::exclude_list "const,*.md"`

**Returns:** `0` always

## Limitations

- An option with a value is written `--option=value`, and `-v` always prints the version (see the [differences with docopt](parse_args.md#differences-with-docopt)).
- The options of a group are given before its subcommand: `app --log-level=debug greet`, not `app greet --log-level=debug`.
- A folder without main script is not a group: its subcommands are listed but cannot be routed to.

## Roadmap

_No feature planned for the moment._

## See Also

- [parse_args.md](parse_args.md) - docopt specifications, used to parse the arguments of the commands
- [log.md](log.md) - Logging, used internally by this library
