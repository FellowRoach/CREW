# Resource benchmark

This fixture measures the path-first Resource index and the eager compatibility
path on the current machine. It runs in an isolated temporary Godot project,
so it does not create benchmark content in the repository.

```sh
./scripts/run-resource-benchmark.sh smoke
./scripts/run-resource-benchmark.sh standard
./scripts/run-resource-benchmark.sh full
```

Profiles use these dataset sizes:

- `smoke`: 1,000 light and heavy Resources;
- `standard`: 1,000 and 5,000 light and heavy Resources;
- `full`: 1,000, 5,000, 10,000, and 50,000 light and heavy Resources.

The output is one JSON document on stdout. To run a custom size without adding
another profile:

```sh
CREW_RESOURCE_BENCHMARK_COUNTS=25000 ./scripts/run-resource-benchmark.sh smoke
```

The light dataset contains scalar properties. The heavy dataset adds an
external asset and a nested Resource, approximating a content definition whose
deserialization has meaningful dependencies.

Measured fields are microseconds for seeding, index construction, index reuse,
eager discovery, indexed page reads, and cold/warm identity lookup. Compare
ratios on the same machine rather than treating absolute timings as guarantees:

- `index_build_usec` is the cost of the first path/type/UID scan;
- `index_reuse_usec` is the cost after the in-memory index is current;
- `eager_discover_usec` is the full Resource materialization baseline;
- `indexed_page_usec` measures a first page through the indexed policy;
- `indexed_page_warm_usec` measures a repeated page with a reusable source;
- `identity_cold_usec` includes the first identity map build;
- `identity_warm_usec` measures a repeated identity lookup.

This benchmark does not emulate every game query. Predicates, arbitrary
property ordering, catalogs, and memory sources still need materialization for
correctness. Its purpose is to reveal when folder discovery, page access, or
identity lookup becomes a practical concern on a project and machine.
