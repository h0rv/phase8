# Parser AST

`parse(tokens)` returns a statement array. Every tagged node has `first` and `last`, inclusive one-based token indices. Blocks are plain arrays. Optional fields are absent when unused. Lists are in source order.

## Statements

| tag | fields |
| --- | --- |
| `local`, `global` | `names` (name nodes), `values` (expressions), optional `attr` (prefix attribute string), `star` (true for `global *`). Each name can have its own postfix `attr` string. |
| `assign` | `targets`, `values` (expression arrays) |
| `callstmt` | `expr` (call) |
| `funcstmt` | `target` (name or field), `func` (function expression), `scope` (`local`, `global`, or absent), optional `method` (method string; target excludes that final method) |
| `do` | `body` |
| `while`, `repeat` | `cond`, `body` |
| `if` | `branches` (array of plain records with `cond`, `body`), optional `otherwise` (block) |
| `fornum` | `name` (name node), `start`, `stop`, optional `step`, `body` |
| `forin` | `names` (name nodes), `values`, `body` |
| `return` | `values` |
| `break` | no extra fields |
| `goto`, `label` | `name` (string) |

Empty statements are omitted. A trailing semicolon is not included in statement spans.

## Expressions

| tag | fields |
| --- | --- |
| `name` | `name` (string) |
| `field` | `base`, `name` (string) |
| `index` | `base`, `key` |
| `call` | `callee`, `args`, optional `method` (string; callee is the receiver) |
| `string`, `number`, `boolean`, `nil` | `value` (raw token text) |
| `vararg` | no extra fields |
| `paren` | `expr` |
| `binary` | `op`, `operator` (token index), `left`, `right` |
| `unary` | `op`, `operator` (token index), `right` |
| `function` | `params` (name nodes, excluding implicit self), `vararg` (boolean), optional `varname` (name node), `body` |
| `table` | `entries` (array of entry nodes) |

Table entries have tags `item` (`value`), `nameditem` (`name` string, `value`), or `keyitem` (`key`, `value`).
