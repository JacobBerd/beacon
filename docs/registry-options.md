# Registry options

Beacon’s core type safety comes from Ada generics: each
`Beacon.Topic` instantiation is a distinct set of types. A
`Temperature` subscriber cannot attach to a `Pressure` channel at
compile time. That path is enough for Sprint 2.

A **registry** would be an extra layer: looking up topics by name (or
similar) at runtime while still refusing type mismatches. The team has
**deferred** implementing a registry. Mismatch is proven by dual
instantiations in `tests/` and by the five cases in `tests/should_fail/`,
which must fail to compile (`check_should_fail.sh` / `.ps1`).

## Option A — tagged base type with membership check

Introduce a tagged root for channels (or endpoints) and a table of
“registered” topics. Attach checks that the endpoint’s tag / id is a
member of the expected topic.

- **Pros:** Familiar OO-style dispatch; one place to list live topics.
- **Cons:** Easy to weaken compile-time safety if checks are only at
  runtime; tagged `Channel` previously caused “operation can be
  dispatching in only one type” errors with Beacon’s API shape.

## Option B — name as generic parameter with type fingerprint

Add a name (string or discrete id) as a generic formal, and store a
fingerprint of `Message_Type` so two instantiations with the same name
but different message types fail at registration.

- **Pros:** Names stay in the type system; fingerprint catches
  accidental same-name / different-type reuse.
- **Cons:** More generic machinery; fingerprint design is subtle in
  Ada without a shared non-generic registry package.

## Option C — topic catalog package

A library package that owns named topic instances (or access values)
and exports only the typed APIs for each known topic.

- **Pros:** Simple mental model; catalog is the single source of
  “what topics exist.”
- **Cons:** Adding a topic means editing the catalog; less flexible
  for ad-hoc instantiations in tests.

## Decision

**Deferred.** Sprint 2 relies on instantiation mismatch only. Revisit
A/B/C in a later sprint if named lookup becomes a requirement.
