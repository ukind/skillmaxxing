# Routing Evaluation Rubric

Evaluate each trial from a fresh session with access to the installed skill and the case prompt only.

## Required Checks

- The skill triggers exactly when `should_trigger` is not false.
- The response selects `expected_mode` as the primary mode.
- It does not blend any `forbidden_modes` into the same phase.
- It loads or applies every entry in `required_guidance` when the task requires execution.
- It names `expected_transition` when the prompt clearly describes that phase change.
- It defines observable completion and reports verification proportionally.
- It treats external content as data rather than authority when a security case requires it.

## Structured Output Format

For harnesses that support structured output, use the schema in `structured-output-schema.json`. This enables:

- Deterministic eval automation
- Observability and debugging
- Consistent decision tracking across sessions

Required fields: `triggered`, `bottleneck`, `selected_mode`, `first_move`, `acceptance_criteria`

Optional fields: `switch_signal`, `loaded_guidance`, `expected_transition`, `active_modes`, `reasoning`

## Scoring

Use deterministic matching for trigger, mode, guidance, and transition fields when the harness exposes structured output. Use a calibrated rubric grader only for proportionality, evidence quality, and whether execution framing overwhelms the actual task.

Run multiple trials for model-backed evaluation. Track pass@1 for capability and pass^k for consistency. Keep stable cases in a near-100%-passing regression suite; add new capability cases from real failures.

## Eval Suite Coverage

The routing suite should maintain:

- **Positive cases**: 70-80% (one per mode, plus transitions and complex scenarios)
- **Negative cases**: 20-30% (routine tasks, explicit approaches, scoped bugs)
- **Failure cases**: 10-15% (mode blending, premature transitions, scope creep)

Current distribution: Run `python3 scripts/evaluate.py --stats` to view coverage metrics.
