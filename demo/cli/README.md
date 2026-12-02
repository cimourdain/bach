# CLI Demo - Folder Based Command Line Client

`mycli` is a demo command line client whose commands are scripts and folders, built with the bach libraries:

- **[parse_args](../../libs/parse_args.md)** (`bach parse_args::from_spec`): every command describes its arguments with a [docopt](http://docopt.org) specification, which also gives its help (`-h`, `--help`), its version (`-v`, `--version`), the allowed values (`[choices: ...]`), the default values, and the subcommand to route to.
- **[cli](../../libs/cli.md)** (`bach cli::parse`, `bach cli::route`): parses the arguments of each command with its specification, discovers the subcommands of a folder and routes to them.
- **[log](../../libs/log.md)** and **[user_msg](../../libs/user_msg.md)**: logs (level set by `mycli --log-level=<level>`) and user messages.
- **[bash_utils](../../libs/bash_utils.md)**: JSON output of `mycli system info --format=json`.

## Capabilities

- **Folder based command structure**: `cmd/notes/add` is run by `mycli notes add`. A folder is a group command: its `main` script routes to the scripts and subfolders next to it. Groups can be nested (`mycli system env show`).
- **docopt specifications**: help and version at every level, argument parsing, validation, allowed and default values.
- **Routing**: a group parses its own options and the subcommand name, then runs the subcommand with the remaining arguments.
- **Local functions as subcommands**: a group can implement subcommands in functions named `local::<name>`, without a script (`mycli notes count`).
- **Generated help**: the list of subcommands (and the allowed values of `<command>`) is generated from the folder and the local functions.
- **Two execution modes**: every command script works through `mycli` and when run directly (`./cmd/notes/add hello`), with the same arguments and help.
- **Global options**: `mycli --log-level=debug ...` is inherited by every subcommand.

## Structure

```text
demo/cli/
├── mycli                  # Entry point: global options, routes to cmd/
├── init-cmd.sh            # Sourced by every command script: imports bach, initializes the cli configuration
├── cmd/
│   ├── greet              # mycli greet                (leaf command)
│   ├── notes/             # mycli notes                (group command)
│   │   ├── main           #   router + local::count, local::path functions
│   │   ├── const          #   constants, not a subcommand
│   │   ├── add            #   mycli notes add
│   │   ├── list           #   mycli notes list
│   │   └── clear          #   mycli notes clear
│   └── system/            # mycli system               (group command)
│       ├── main
│       ├── info           #   mycli system info
│       └── env/           #   mycli system env         (nested group command)
│           ├── main
│           ├── show       #     mycli system env show
│           └── check      #     mycli system env check
├── demo.sh                # Tour of the CLI
└── .libs/                 # bach libraries (created by bach, git ignored)
```

Conventions:

| Item | Convention |
|---|---|
| Subcommand | An executable file of the folder, its name is the subcommand name |
| Group command | A folder with an executable `main` script |
| Local subcommand | A `local::<name>` function declared in a `main` script |
| Not a subcommand | Non executable files, the `main` script, and files matching the exclude list (`const,*.md`, set in `init-cmd.sh`) |
| Summary in the help | A `# summary: <text>` comment at the top of the script, or on the `local::<name>() {` line |

## Writing a Command

### Leaf Command

A leaf command sources `init-cmd.sh`, parses its arguments with `bach cli::parse` and reads them from the bach parsed arguments:

```bash
#!/bin/bash
# summary: Greet one or more people

source "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../init-cmd.sh"

SPEC='Greet one or more people.

Usage:
  {{CMD}} [--shout] [--lang=<lang>] <name>...

Options:
  --shout        Greet in upper case.
  --lang=<lang>  Language of the greeting [default: en] [choices: en, fr, es]

Version: 1.0.0
'

main() {
    bach cli::parse "$SPEC" "$@" || exit 1
    declare -n args="${__BACH_PARSED_ARGS[options]}"

    echo "Hello ${args[<name>]} (${args[lang]}, shout: ${args[shout]})"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
```

The path to `init-cmd.sh` depends on the depth of the script (`../`, `../../`, ...). See the [parse_args documentation](../../libs/parse_args.md#specification-syntax) for the specification syntax and the [result keys](../../libs/parse_args.md#result).

### Group Command

A group command is the `main` script of a folder. Its usage names the subcommand `<command>` and `bach cli::route` does the rest:

```bash
#!/bin/bash
# summary: Manage a list of notes

source "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../../init-cmd.sh"

SPEC='Manage a list of notes.

Usage:
  {{CMD}} <command> [<args>...]

Commands:
{{COMMANDS}}

Arguments:
  <command>  Command to run [choices: {{COMMAND_CHOICES}}]

Version: 0.2.0
'

# Local subcommand: mycli notes count
local::count() { # summary: Count the notes
    bach cli::parse 'Usage:
  {{CMD}} [--tag=<tag>]' "$@" || return 1
    declare -n args="${__BACH_PARSED_ARGS[options]}"
    # ...
}

main() {
    bach cli::route "$SPEC" "$@"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
```

To handle the options of a group before its subcommand runs, declare a `cli::on_group_options` function: it is called by `cli::route` with the parsed options in `__BACH_CLI_GROUP_ARGS` (see the `--log-level` option of [mycli](./mycli)).

## Exposed Functions

The demo uses the functions of the [cli library](../../libs/cli.md), configured in [init-cmd.sh](./init-cmd.sh):

| Function | Used by | Purpose |
|---|---|---|
| `bach cli::config::name "mycli"` | `init-cmd.sh` | Name of the CLI, first word of `{{CMD}}` |
| `bach cli::config::commands_root_path "cmd"` | `init-cmd.sh` | Folder of the commands: `cmd/notes/add` is `mycli notes add` |
| `bach cli::config::exclude_list "const,*.md"` | `init-cmd.sh` | Files of a command folder that are not subcommands |
| `bach cli::parse "$SPEC" "$@"` | leaf commands, local subcommands | Parse the arguments with the docopt specification |
| `bach cli::route "$SPEC" "$@"` | `mycli`, `cmd/**/main` | Parse the group options and run the subcommand |

The specifications use placeholders, replaced before parsing:

| Placeholder | Replaced by | Example |
|---|---|---|
| `{{CMD}}` | The full command | `mycli notes add` |
| `{{COMMANDS}}` | The subcommands of a group with their summary, one per line | `  add    Add a note` |
| `{{COMMAND_CHOICES}}` | The subcommands of a group, comma separated | `add, clear, list, count, path` |

See the [cli library documentation](../../libs/cli.md) for the routing rules and the configuration.

## Running the Demo

```bash
cd demo/cli
bash demo.sh
```

Or try the CLI:

```bash
./mycli --help
./mycli greet Ada Linus --lang=fr --times=2
./mycli notes add Buy milk --tag=home
./mycli notes list --format=json
./mycli notes count --tag=home
./mycli system env check HOME EDITOR
./mycli --log-level=debug system info
./cmd/system/env/show HOME     # Direct execution
```

The notes are stored in `$MYCLI_NOTES_FILE` (default: `${TMPDIR:-/tmp}/mycli-notes.tsv`).

## Usage Examples

For sourcing in your local context, see [README.md](../../README.md).

To build your own CLI from this demo:

1. Copy `mycli`, `init-cmd.sh` and the `cmd/` folder.
2. Download `bach.sh` in your CLI (e.g. `lib/bach/bach.sh`) and update its path in `init-cmd.sh` (the demo sources the one of this repository).
3. Choose where the bach libraries are stored (`__BACH_CONFIG["libs_local_path_default"]` in `init-cmd.sh`): they are downloaded there the first time a command uses them. Commit them to pin their version.
4. Rename `mycli` and set its name with `bach cli::config::name` in `init-cmd.sh`.

## Limitations

- An option with a value must be written `--option=value` (see the [differences with docopt](../../libs/parse_args.md#differences-with-docopt)).
- `-v` always prints the version: it cannot be used for another option.
- The options of a group must be given before its subcommand: `mycli --log-level=debug greet Ada`, not `mycli greet Ada --log-level=debug`.
