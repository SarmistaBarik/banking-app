# FEAT-002 Implementation notes

## Deviations

None. Design section 9, tasks 1 to 9, is implemented as written.

## Design issues

| ID | Issue | Effect |
|---|---|---|
| DI-1 (minor, documentation) | Design sections 2 and 7 say a body up to 8 KiB is always accepted and an amount can have thousands of digits. That holds only for an amount sent as a **string**. An amount sent as a **JSON number** with more than 1,000 characters is refused by Jackson's default `maxNumberLength`. | `400` with the generic detail, balance unchanged. Not worked around. Covered by `DepositControllerWebTest`. |

DI-1 is **resolved**: accepted by the human on 2026-12-23 ("Accept it, continue"). The behaviour stays as built; no design change and no code change.
No design issue is open.

Both framework assumptions of tasks 6 and 7 hold otherwise: body faults arrive as `HandlerMethodValidationException` with field errors,
and 8,192 bytes are accepted while 16,500 and 20,000 bytes are refused.

## Note for QA

On Kubernetes, `UnknownHealthPathFilter` already answers `404` for the probe paths, so an HTTP test cannot show whether the probe groups are off.
`HealthProbesDisabledTest` asserts on `HealthEndpointGroups` instead.
