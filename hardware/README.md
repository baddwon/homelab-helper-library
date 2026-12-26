# Hardware profiles

What a machine is made of: drive bays, slots, memory limits, and the fixed parts. Homelab Helper reads the maker
and model the machine reports about itself, picks the matching profile, and asks the owner only what is left.

| Folder | Holds | Matched on |
| --- | --- | --- |
| `servers/` | complete machines (Dell, HPE...) | system maker and model (`/sys/class/dmi/id/sys_vendor`, `product_name`) |
| `boards/` | motherboards, for custom builds | board maker and model (`board_vendor`, `board_name`) |

A machine with no profile still works: the helper shows what the board reports and asks for the rest. Those
answers stay on the owner's server and never belong here.

## Keys

| Where | Keys |
| --- | --- |
| top of the file | `kind` (`server` or `board`), `maker`, `model`, `match-vendor`, `match-name`, `board` (a file in `boards/`), `form-factor`, `cpu-sockets`, `cpu-supported`, `memory-slots`, `memory-max`, `memory-type`, `management`, `psu-bays`, `sata-ports`, `sas-ports`, `nics`, `source`, `checked` |
| `[variant-NAME]` | a layout the model name can't tell apart: `label`, `bays`, `clue-disks-max` (most disks its bays hold), `backplane`, `source` |
| `[slot-N]` | one expansion slot: `label`, `riser`, `riser-option`, `type`, `lanes` (size of the connector), `electrical` (lanes that work), `size`, `cpu`, `shares`, `variant`, `source` |
| `[onboard-NAME]` | a fixed part: `label`, `what`, `source` |

## Rules

1. Every section has a `source`: the maker's manual, technical guide or spec sheet, with the page or section.
2. A fact the maker doesn't state, or states two ways, is left out. Say so in a comment. Never guess.
3. `checked = not yet` until a person has compared the file with the document, then the date and how.
4. No serial numbers, service tags, or names of anyone's own machines.
5. `.github/check-hardware.sh` must pass.
