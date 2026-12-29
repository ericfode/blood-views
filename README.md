# blood-views

[![BloodPkg](https://bloodpkg.org/badge/ericfode/blood-views.svg)](https://bloodpkg.org/pkg/ericfode/blood-views/)

Views over changing facts, for Blood. You declare what a view is made of. A change to one row then updates only the rows that depend on it, and each reader gets what changed since it last looked. The package is pure (`caps: []`).

```sh
blood pkg add github:ericfode/blood-views@v0.2.0 --path pkg/views
```

## Entry points

| Name | What it does |
|---|---|
| `Table` | An input. `set`, `remove` or `replace_all` rows, then `commit` returns the net change as a `Delta`. `absorb` keeps a copy of any view. |
| `Delta` | At most one change per key, each with the row before and after. `Delta.arrivals` makes one from rows that are only ever added, without storing them. |
| `Select` | Filters and maps rows. Rule: `Selecting`. |
| `Lookup` | Joins each row to one row of another table by key. Rule: `Looking`, with `found` and `missing`. Without `missing` it is an inner join. |
| `Pairs` | Joins every left row to every right row with the same link. Rule: `Pairing`. |
| `Totals` | A count and an exact sum for each group. Rule: `Sharing`. Implement `Amount` to sum your own type, and answer `.None` where a result does not fit it. |
| `Groups` | Any result for each group, such as a minimum or a ranking, from its members in key order. Rule: `Grouping`. |
| `Feed` | Keeps a view for readers. `since(cursor)` returns the changes, all rows if the reader is too far behind, or nothing if it is current. |
| `Follower` | A reader's copy. `take` refuses news that does not start at its cursor (`Gap`) and news that no feed could have sent (`Garbled`). It then stays as it was. |

## Example

Open orders with the customer's name, and the amount open for each customer:

```blood
@derive(Eq)
pub struct Order { pub customer: u64, pub cents: i64, pub open: bool }

@derive(Eq)
pub struct Line { pub customer: str, pub cents: i64 }

pub struct OpenOrder {}

impl views.Looking<u64, Order, u64, str, Line> for OpenOrder {
    fn key(r: OpenOrder, id: u64, o: Order) -> Option<u64> { if o.open { .Some(o.customer) } else { .None } }
    fn found(r: OpenOrder, id: u64, o: Order, name: str) -> Option<Line> { .Some(Line { customer: name.clone(), cents: o.cents }) }
}

pub struct OpenAmount {}

impl views.Sharing<u64, Line, str, i64> for OpenAmount {
    fn share(r: OpenAmount, id: u64, l: Line) -> Option<(str, i64)> { .Some((l.customer.clone(), l.cents)) }
}

test "the amount open for each customer" {
    let orders: views.Table<u64, Order> = views.Table.new()
    let customers: views.Table<u64, str> = views.Table.new()
    let lines: views.Lookup<u64, Order, u64, str, OpenOrder> = views.Lookup.new(OpenOrder {})
    let amounts: views.Totals<str, i64, OpenAmount> = views.Totals.new(OpenAmount {})
    let page: views.Feed<str, views.Total<i64>> = views.Feed.new(1, 1_000)

    customers.set(7, "Ada")
    orders.set(1, Order { customer: 7, cents: 500, open: true })
    orders.set(2, Order { customer: 7, cents: 250, open: true })
    let open = lines.apply(orders.commit(), customers.commit())?
    page.absorb(amounts.apply(open)?)?
    let seen = page.cursor()

    orders.set(1, Order { customer: 7, cents: 500, open: false })
    let closed = lines.apply(orders.commit(), customers.commit())?
    page.absorb(amounts.apply(closed)?)?

    let .Some(news) = page.since(.Some(seen)) else { fail views.Drift { at: 0 } }
    assert news.body == .Changes { set: [("Ada", views.Total { count: 1, sum: 250 })], gone: [] }
}
```

## Rules to keep

- Give every change to every view that reads it, once. A view that holds rows fails with `Drift` when a change does not fit, and stays as it was. `Totals` keeps no rows, so it only notices a removal that its groups cannot hold: from a group that is not there, of more than a `u64` sum has, or of the last member with another amount than what is left.
- After `Drift`, build the views again and feed them `table.all()`.
- `Totals` fails with `TooLarge` when a sum leaves its range, and stays as it was. It adds the arrivals of a delta before it takes away the departures.
- When two inputs of a join change together, pass both deltas in one `apply`.
- A rule may use only its arguments and its own fields. For a view that depends on time, make the time an input.
- Give a `Feed` a new `epoch` each time it is built, for example the start time of the process. That is how a reader from before a restart is told to start again.
- Row order in a `Table`, a `Delta` or a reset has no meaning.
- Maps are not hardened against keys chosen by an attacker.

## What you can rely on

| Promise | Where it is stated |
|---|---|
| A group in `Totals` has at least one member | the type `Members` |
| The version of a `Feed` only goes up | contract on `later` |
| A `Follower` takes changes only within one epoch and only forward | the failure `Garbled`, since news can come from outside |
| A delta names a key once and never a row that stayed the same | model |
| A delta applies only to the rows it was made from | the failure `Drift`, and the model gives each delta twice |
| Totals, groups and the indexes behind the joins equal a recount | model |

A broken contract or type stops the program, so they state only what the library itself guarantees. Your rows, amounts and news give a failure instead. Two limits remain. A rule or an `Amount` of your own can stop the program by itself. `Members(n)` stops it when you make one from 0, so use `Members.check(n)` for a number from outside.

## Checks

`bash gate.sh` runs them. Every pair of simultaneous changes from every small state, and long random histories, end where computing from the start does. A model of readers covers lost, late and reordered replies and one restart. Both also run broken variants that must be caught.

## Status

Early, like Blood itself. It is tested with Blood 0.0.19 and may need changes for later versions. The interface can change between tags, so pin one.

Bug reports are welcome as issues. Include the Blood version and a small example. For a security problem, use "Report a vulnerability" on the Security tab instead.

MIT license, see [LICENSE](LICENSE).

Other libraries in this set:

- [blood-mcp](https://github.com/ericfode/blood-mcp): Model Context Protocol servers and clients
- [blood-oauth](https://github.com/ericfode/blood-oauth): OAuth 2.1 authorization server
- [blood-passkey](https://github.com/ericfode/blood-passkey): passkey sign-in (WebAuthn)
- [blood-pgkit](https://github.com/ericfode/blood-pgkit): PostgreSQL sessions, transactions with a known outcome, and typed rows
- [blood-workers](https://github.com/ericfode/blood-workers): work in separate processes
- [blood-spacemolt](https://github.com/ericfode/blood-spacemolt): typed client and fake server for the game SpaceMolt
